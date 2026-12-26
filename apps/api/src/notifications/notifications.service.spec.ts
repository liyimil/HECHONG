import { PrismaService } from '@hepet/database';
import { NotificationsService } from './notifications.service';

describe('NotificationsService', () => {
  it('rejects snooze from a notification sent before a one-off move', async () => {
    const transaction = {
      notification: {
        findFirst: jest.fn().mockResolvedValue({
          householdId: 'home',
          status: 'SENT',
          payload: { taskVersion: 1 },
          task: { status: 'SCHEDULED', version: 2 },
        }),
        create: jest.fn(),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'member' }) },
      idempotencyRequest: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const prisma = {
      $transaction: (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
    } as unknown as PrismaService;
    await expect(
      new NotificationsService(prisma).snooze('user', 'old', {
        requestId: 'request',
        minutes: 10,
      }),
    ).rejects.toMatchObject({ response: { code: 'TASK_NOT_REMINDABLE' } });
    expect(transaction.notification.create).not.toHaveBeenCalled();
  });

  it('creates a deterministic pet and task-type preference scope with audit and sync events', async () => {
    const userId = '11111111-1111-4111-8111-111111111111';
    const householdId = '22222222-2222-4222-8222-222222222222';
    const petId = '33333333-3333-4333-8333-333333333333';
    const preferenceCreate = jest.fn((argument: { data: Record<string, unknown> }) => ({
      id: '44444444-4444-4444-8444-444444444444',
      version: 1,
      petId: null,
      taskType: null,
      ...argument.data,
    }));
    const transaction = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      pet: { findFirst: jest.fn().mockResolvedValue({ id: petId }) },
      notificationPreference: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: preferenceCreate,
      },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 6n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const response = await new NotificationsService(prisma).setPreference(userId, householdId, {
      requestId: '55555555-5555-4555-8555-555555555555',
      petId,
      taskType: 'MEDICATION',
      enabled: false,
    });

    expect(response.scopeKey).toBe(`household:${householdId}:pet:${petId}:task:MEDICATION`);
    expect(response.enabled).toBe(false);
    expect(transaction.changeEvent.create).toHaveBeenCalledTimes(1);
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
  });
});
