import { CareRecordValidity, CareTaskStatus, Prisma, PrismaService } from '@hepet/database';
import { randomUUID } from 'node:crypto';
import { CareRecordsService } from './care-records.service';

const integration = process.env.RUN_DATABASE_INTEGRATION === '1' ? describe : describe.skip;

function createConcurrentServices(prismas: PrismaService[]) {
  let arrivals = 0;
  let retryLookups = 0;
  let release!: () => void;
  const ready = new Promise<void>((resolve) => {
    release = resolve;
  });

  const services = prismas.map((prisma) => {
    const database = {
      $transaction: <T>(operation: (transaction: Prisma.TransactionClient) => Promise<T>) =>
        prisma.$transaction(async (transaction) => {
          let firstLookup = true;
          const idempotencyRequest = new Proxy(transaction.idempotencyRequest, {
            get(target, property, receiver): unknown {
              if (property !== 'findUnique') {
                return Reflect.get(target, property, receiver) as unknown;
              }
              return async (...args: Parameters<typeof target.findUnique>) => {
                const prior = await target.findUnique(...args);
                if (!firstLookup) {
                  retryLookups += 1;
                  return prior;
                }
                firstLookup = false;
                if (prior) return prior;
                arrivals += 1;
                if (arrivals === prismas.length) release();
                await ready;
                return prior;
              };
            },
          });
          const synchronized = new Proxy(transaction, {
            get(target, property, receiver): unknown {
              if (property === 'idempotencyRequest') return idempotencyRequest;
              return Reflect.get(target, property, receiver) as unknown;
            },
          });
          return operation(synchronized);
        }),
    } as unknown as PrismaService;
    return new CareRecordsService(database);
  });

  return {
    services,
    retryLookups: () => retryLookups,
  };
}

integration('CareRecordsService PostgreSQL concurrency', () => {
  const prisma = new PrismaService();
  const concurrentPrismas = [new PrismaService(), new PrismaService()];
  let userId: string;
  let householdId: string;
  let petId: string;
  let planId: string;
  let taskId: string;
  let recordId: string;

  beforeAll(async () => {
    await Promise.all([prisma.$connect(), ...concurrentPrismas.map((client) => client.$connect())]);
    const user = await prisma.user.create({
      data: { nickname: 'correction-concurrency-test', phoneHash: `test-${randomUUID()}` },
    });
    userId = user.id;
    const household = await prisma.household.create({
      data: { name: 'correction-concurrency-test' },
    });
    householdId = household.id;
    await prisma.membership.create({ data: { userId, householdId, role: 'CREATOR' } });
    const pet = await prisma.pet.create({
      data: { householdId, name: 'test-pet', species: 'CAT' },
    });
    petId = pet.id;
    const plan = await prisma.carePlan.create({
      data: {
        householdId,
        petId,
        name: 'correction-concurrency-test',
        taskType: 'FEEDING',
        riskLevel: 'MEDIUM',
        timezone: 'Asia/Shanghai',
        scheduleRule: { type: 'ONCE' },
        startsAt: new Date('2026-07-18T00:00:00.000Z'),
      },
    });
    planId = plan.id;
    const task = await prisma.careTask.create({
      data: {
        householdId,
        petId,
        planId,
        name: 'correction-concurrency-test',
        taskType: 'FEEDING',
        riskLevel: 'MEDIUM',
        originalStartAt: new Date('2026-07-18T02:00:00.000Z'),
        scheduledStartAt: new Date('2026-07-18T02:00:00.000Z'),
        scheduledEndAt: new Date('2026-07-18T03:00:00.000Z'),
        status: CareTaskStatus.COMPLETED,
        completedAt: new Date('2026-07-18T02:30:00.000Z'),
      },
    });
    taskId = task.id;
    const record = await prisma.careRecord.create({
      data: {
        taskId,
        actorUserId: userId,
        type: 'COMPLETION',
        performedAt: task.completedAt!,
        source: 'APP',
      },
    });
    recordId = record.id;
  });

  afterAll(async () => {
    if (taskId) {
      await prisma.outboxEvent.deleteMany({ where: { aggregateId: taskId } });
      await prisma.changeEvent.deleteMany({ where: { householdId } });
      await prisma.auditLog.deleteMany({ where: { householdId } });
      await prisma.idempotencyRequest.deleteMany({ where: { userId } });
      await prisma.careRecord.deleteMany({ where: { taskId, replacesRecordId: { not: null } } });
      await prisma.careRecord.deleteMany({ where: { taskId } });
      await prisma.careTask.delete({ where: { id: taskId } });
      await prisma.carePlan.delete({ where: { id: planId } });
      await prisma.pet.delete({ where: { id: petId } });
      await prisma.membership.deleteMany({ where: { householdId } });
      await prisma.household.delete({ where: { id: householdId } });
      await prisma.user.delete({ where: { id: userId } });
    }
    await Promise.all([
      prisma.$disconnect(),
      ...concurrentPrismas.map((client) => client.$disconnect()),
    ]);
  });

  it('returns one stored result when two identical corrections pass the initial lookup together', async () => {
    const requestId = randomUUID();
    const input = {
      requestId,
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T02:35:00.000Z',
      reasonCode: 'WRONG_TIME',
      source: 'APP',
    } as const;
    const { services, retryLookups } = createConcurrentServices(concurrentPrismas);

    const responses = await Promise.all([
      services[0]!.correct(userId, householdId, recordId, input),
      services[1]!.correct(userId, householdId, recordId, input),
    ]);

    expect(responses[0]).toEqual(responses[1]);
    expect(responses[0]?.appendedRecord.actorUserId).toBe(userId);
    expect(retryLookups()).toBe(1);
    expect(
      await prisma.careRecord.findUnique({ where: { id: recordId }, select: { validity: true } }),
    ).toEqual({ validity: CareRecordValidity.SUPERSEDED });
    expect(
      await prisma.careRecord.count({
        where: { taskId, type: 'CORRECTION', validity: CareRecordValidity.VALID },
      }),
    ).toBe(1);
    expect(await prisma.idempotencyRequest.count({ where: { userId, requestId } })).toBe(1);
    expect(
      await prisma.changeEvent.count({
        where: { householdId, resourceId: taskId, changeType: 'CORRECTED' },
      }),
    ).toBe(1);
    expect(
      await prisma.outboxEvent.count({
        where: { aggregateId: taskId, eventType: 'CARE_RECORD_CORRECTED' },
      }),
    ).toBe(1);
    expect(
      await prisma.auditLog.count({ where: { householdId, action: 'CARE_RECORD_CORRECTED' } }),
    ).toBe(1);
  });
});
