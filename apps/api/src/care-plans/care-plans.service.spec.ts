import {
  CareTaskStatus,
  CareTaskType,
  MembershipRole,
  PrismaService,
  TaskAssignmentMode,
  TaskRiskLevel,
} from '@hepet/database';
import { CarePlansService } from './care-plans.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';
const petId = '33333333-3333-4333-8333-333333333333';
const planId = '44444444-4444-4444-8444-444444444444';
const backupUserId = '55555555-5555-4555-8555-555555555555';

describe('CarePlansService', () => {
  beforeEach(() => {
    jest.useFakeTimers().setSystemTime(new Date('2026-07-18T01:00:00.000Z'));
  });

  afterEach(() => jest.useRealTimers());

  it('creates a plan, fourteen task snapshots, change event, audit and outbox atomically', async () => {
    const plan = {
      id: planId,
      householdId,
      petId,
      assigneeUserId: userId,
      assignmentMode: TaskAssignmentMode.PRIMARY_BACKUP,
      assigneeUserIds: [userId, backupUserId],
      name: 'Breakfast',
      taskType: CareTaskType.FEEDING,
      riskLevel: TaskRiskLevel.MEDIUM,
      timezone: 'Asia/Shanghai',
      scheduleRule: {
        type: 'DAILY_FIXED',
        startDate: '2026-07-18',
        localTime: '08:00',
        windowMinutes: 60,
      },
      startsAt: new Date('2026-07-18T00:00:00.000Z'),
      endsAt: null,
      pausedAt: null,
      version: 1,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    const transaction = {
      membership: {
        findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }),
        count: jest.fn().mockResolvedValue(2),
      },
      pet: { findFirst: jest.fn().mockResolvedValue({ id: petId }) },
      carePlan: { create: jest.fn().mockResolvedValue(plan) },
      careTask: { createMany: jest.fn().mockResolvedValue({ count: 14 }) },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 3n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const entitlement = {
      assertCanAddPlan: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService;
    const result = await new CarePlansService(prisma, entitlement).create(userId, householdId, {
      petId,
      name: ' Breakfast ',
      taskType: 'FEEDING',
      riskLevel: 'MEDIUM',
      timezone: 'Asia/Shanghai',
      localTime: '08:00',
      windowMinutes: 60,
      startDate: '2026-07-18',
      assignmentMode: 'PRIMARY_BACKUP',
      assigneeUserIds: [userId, backupUserId],
    });

    expect(result.generatedTaskCount).toBe(14);
    expect(transaction.careTask.createMany).toHaveBeenCalledWith(
      expect.objectContaining({
        skipDuplicates: true,
        data: expect.arrayContaining([
          expect.objectContaining({
            name: 'Breakfast',
            taskType: CareTaskType.FEEDING,
            assignmentMode: TaskAssignmentMode.PRIMARY_BACKUP,
            assigneeUserIds: [userId, backupUserId],
          }),
        ]),
      }),
    );
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
  });

  it('regenerates only future untouched tasks when a plan changes', async () => {
    const before = {
      id: planId,
      householdId,
      petId,
      assigneeUserId: null,
      assignmentMode: TaskAssignmentMode.EVERYONE,
      assigneeUserIds: [],
      name: 'Breakfast',
      taskType: CareTaskType.FEEDING,
      riskLevel: TaskRiskLevel.MEDIUM,
      timezone: 'Asia/Shanghai',
      scheduleRule: {
        type: 'DAILY_FIXED',
        startDate: '2026-07-18',
        localTime: '08:00',
        windowMinutes: 60,
      },
      startsAt: new Date('2026-07-18T00:00:00.000Z'),
      endsAt: null,
      pausedAt: null,
      version: 1,
    };
    const updated = {
      ...before,
      name: 'Late breakfast',
      scheduleRule: { ...before.scheduleRule, localTime: '09:00' },
      version: 2,
    };
    const transaction = {
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }) },
      carePlan: {
        findFirst: jest.fn().mockResolvedValue(before),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: jest.fn().mockResolvedValue(updated),
      },
      careTask: {
        deleteMany: jest.fn().mockResolvedValue({ count: 13 }),
        createMany: jest.fn().mockResolvedValue({ count: 13 }),
      },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 4n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const entitlement = {
      assertCanAddPlan: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService;
    await new CarePlansService(prisma, entitlement).update(userId, householdId, planId, {
      expectedVersion: 1,
      name: 'Late breakfast',
      localTime: '09:00',
    });

    expect(transaction.careTask.deleteMany).toHaveBeenCalledWith({
      where: expect.objectContaining({
        status: CareTaskStatus.SCHEDULED,
        manuallyEditedAt: null,
        records: { none: {} },
      }),
    });
    expect(transaction.careTask.createMany).toHaveBeenCalledWith(
      expect.objectContaining({ skipDuplicates: true }),
    );
  });
});
