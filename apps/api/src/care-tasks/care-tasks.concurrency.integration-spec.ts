import { CareTaskStatus, PrismaService } from '@hepet/database';
import { HttpException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { CareTasksService } from './care-tasks.service';

const integration = process.env.RUN_DATABASE_INTEGRATION === '1' ? describe : describe.skip;

integration('CareTasksService PostgreSQL concurrency', () => {
  const prisma = new PrismaService();
  const service = new CareTasksService(prisma);
  let userId: string;
  let householdId: string;
  let petId: string;
  let planId: string;
  let taskId: string;
  let idempotencyTaskId: string;

  beforeAll(async () => {
    await prisma.$connect();
    const user = await prisma.user.create({
      data: { nickname: 'concurrency-test', phoneHash: `test-${randomUUID()}` },
    });
    userId = user.id;
    const household = await prisma.household.create({ data: { name: 'concurrency-test' } });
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
        name: 'high-risk-test',
        taskType: 'MEDICATION',
        riskLevel: 'HIGH',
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
        name: 'high-risk-test',
        taskType: 'MEDICATION',
        riskLevel: 'HIGH',
        originalStartAt: new Date('2026-07-18T00:00:00.000Z'),
        scheduledStartAt: new Date('2026-07-18T00:00:00.000Z'),
        scheduledEndAt: new Date('2026-07-18T01:00:00.000Z'),
        status: CareTaskStatus.ACTIVE,
      },
    });
    taskId = task.id;
    const idempotencyTask = await prisma.careTask.create({
      data: {
        householdId,
        petId,
        planId,
        name: 'idempotency-test',
        taskType: 'FEEDING',
        riskLevel: 'MEDIUM',
        originalStartAt: new Date('2026-07-18T02:00:00.000Z'),
        scheduledStartAt: new Date('2026-07-18T02:00:00.000Z'),
        scheduledEndAt: new Date('2026-07-18T03:00:00.000Z'),
        status: CareTaskStatus.ACTIVE,
      },
    });
    idempotencyTaskId = idempotencyTask.id;
  });

  afterAll(async () => {
    if (taskId) {
      const taskIds = [taskId, idempotencyTaskId].filter(Boolean);
      await prisma.notification.deleteMany({ where: { taskId: { in: taskIds } } });
      await prisma.careRecord.deleteMany({ where: { taskId: { in: taskIds } } });
      await prisma.outboxEvent.deleteMany({ where: { aggregateId: { in: taskIds } } });
      await prisma.changeEvent.deleteMany({ where: { householdId } });
      await prisma.auditLog.deleteMany({ where: { householdId } });
      await prisma.idempotencyRequest.deleteMany({ where: { userId } });
      await prisma.careTask.deleteMany({ where: { id: { in: taskIds } } });
      await prisma.carePlan.delete({ where: { id: planId } });
      await prisma.pet.delete({ where: { id: petId } });
      await prisma.membership.deleteMany({ where: { householdId } });
      await prisma.household.delete({ where: { id: householdId } });
      await prisma.user.delete({ where: { id: userId } });
    }
    await prisma.$disconnect();
  });

  it('allows exactly one of 50 distinct requests to complete the high-risk task', async () => {
    const results = await Promise.allSettled(
      Array.from({ length: 50 }, () =>
        service.complete(userId, householdId, taskId, {
          requestId: randomUUID(),
          expectedVersion: 1,
          performedAt: new Date().toISOString(),
          source: 'APP',
        }),
      ),
    );
    const fulfilled = results.filter((result) => result.status === 'fulfilled');
    const rejected = results.filter(
      (result): result is PromiseRejectedResult => result.status === 'rejected',
    );

    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(49);
    for (const result of rejected) {
      const reason: unknown = result.reason;
      expect(reason).toBeInstanceOf(HttpException);
      if (!(reason instanceof HttpException)) {
        throw new Error('Concurrent completion returned a non-HTTP error');
      }
      expect(reason.getStatus()).toBe(409);
      expect(reason.getResponse()).toMatchObject({ code: 'TASK_ALREADY_COMPLETED' });
    }
    expect(
      await prisma.careRecord.count({
        where: { taskId, type: 'COMPLETION', validity: 'VALID' },
      }),
    ).toBe(1);
  });

  it('returns one stored business result for 100 concurrent retries with the same requestId', async () => {
    const requestId = randomUUID();
    const input = {
      requestId,
      expectedVersion: 1,
      performedAt: '2026-07-18T02:30:00.000Z',
      source: 'APP',
    } as const;

    const responses = await Promise.all(
      Array.from({ length: 100 }, () =>
        service.complete(userId, householdId, idempotencyTaskId, input),
      ),
    );

    expect(new Set(responses.map((response) => response.record.id)).size).toBe(1);
    expect(new Set(responses.map((response) => response.task.id))).toEqual(
      new Set([idempotencyTaskId]),
    );
    for (const response of responses) {
      expect(response).toEqual(responses[0]);
    }
    expect(await prisma.idempotencyRequest.count({ where: { userId, requestId } })).toBe(1);
    expect(
      await prisma.careRecord.count({
        where: { taskId: idempotencyTaskId, type: 'COMPLETION', validity: 'VALID' },
      }),
    ).toBe(1);
    expect(
      await prisma.changeEvent.count({
        where: { householdId, resourceId: idempotencyTaskId, changeType: 'COMPLETED' },
      }),
    ).toBe(1);
    expect(
      await prisma.outboxEvent.count({
        where: { aggregateId: idempotencyTaskId, eventType: 'CARE_TASK_COMPLETED' },
      }),
    ).toBe(1);
    expect(
      await prisma.auditLog.count({
        where: { resourceId: idempotencyTaskId, action: 'CARE_TASK_COMPLETED' },
      }),
    ).toBe(1);
  });
});
