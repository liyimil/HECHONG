import {
  CareTaskStatus,
  CareTaskType,
  NotificationStatus,
  PrismaService,
  TaskRiskLevel,
} from '@hepet/database';
import { NotificationDeliveryService } from './notification-delivery.service';

function notificationWith(status: CareTaskStatus) {
  return {
    id: '11111111-1111-4111-8111-111111111111',
    householdId: '22222222-2222-4222-8222-222222222222',
    petId: '33333333-3333-4333-8333-333333333333',
    taskId: '44444444-4444-4444-8444-444444444444',
    recipientUserId: '55555555-5555-4555-8555-555555555555',
    status: NotificationStatus.SCHEDULED,
    attempts: 0,
    scheduledAt: new Date('2026-07-18T08:00:00.000Z'),
    task: {
      version: 1,
      id: '44444444-4444-4444-8444-444444444444',
      petId: '33333333-3333-4333-8333-333333333333',
      taskType: CareTaskType.MEDICATION,
      riskLevel: TaskRiskLevel.HIGH,
      status,
    },
    recipient: { devices: [{ id: '66666666-6666-4666-8666-666666666666' }] },
  };
}

function startOwned({ where }: { where: { id: { in: string[] } } }) {
  return where.id.in.map((id) => ({ id }));
}

describe('NotificationDeliveryService', () => {
  it('requeues only abandoned claims and isolates uncertain provider outcomes', async () => {
    const updateMany = jest.fn();
    const prisma = {
      notification: { findMany: jest.fn().mockResolvedValue([]), updateMany },
    } as unknown as PrismaService;
    await new NotificationDeliveryService(prisma, { send: jest.fn() }).deliverDue(new Date(120000));
    expect(updateMany).toHaveBeenCalledWith({
      where: { status: 'CLAIMED', updatedAt: { lt: new Date(60000) } },
      data: { status: 'SCHEDULED', claimId: null, lastErrorCode: 'CLAIM_EXPIRED' },
    });
    expect(updateMany).toHaveBeenCalledWith({
      where: { status: 'SENDING', updatedAt: { lt: new Date(60000) } },
      data: { status: 'FAILED', claimId: null, lastErrorCode: 'DELIVERY_UNKNOWN' },
    });
  });
  it('releases an unsent batch when the final read fails', async () => {
    const initial = notificationWith(CareTaskStatus.ACTIVE);
    const send = jest.fn();
    const updateMany = jest.fn();
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue(initial),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'member' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest
          .fn()
          .mockResolvedValueOnce([initial])
          .mockRejectedValueOnce(new Error('timeout')),
        updateMany,
      },
      $transaction: jest.fn((callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);
    expect(send).not.toHaveBeenCalled();
    expect(updateMany).toHaveBeenCalledWith({
      where: { id: { in: [initial.id] }, status: 'CLAIMED', claimId: expect.any(String) },
      data: {
        status: 'SCHEDULED',
        claimId: null,
        lastErrorCode: 'PRE_SEND_CHECK_FAILED',
      },
    });
  });

  it.each([
    [CareTaskStatus.COMPLETED, 2],
    [CareTaskStatus.ACTIVE, 3],
  ] as const)('drops a task that changed after claim (%s)', async (status, version) => {
    const initial = notificationWith(CareTaskStatus.ACTIVE);
    const send = jest.fn();
    const updateMany = jest.fn();
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue(initial),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'member' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest
          .fn()
          .mockResolvedValueOnce([{ id: initial.id }])
          .mockResolvedValueOnce([{ id: initial.id, task: { status, version } }]),
        updateMany,
      },
      $transaction: jest.fn((callback: (tx: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);
    expect(send).not.toHaveBeenCalled();
    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          status: 'CANCELED',
          lastErrorCode: 'TASK_CHANGED_BEFORE_SEND',
        }),
      }),
    );
  });

  it.each([
    [CareTaskStatus.COMPLETED, 'TASK_TERMINAL'],
    [CareTaskStatus.ACTIVE, 'TASK_VERSION_CHANGED'],
  ] as const)('rejects stale reminders for %s tasks before send', async (status, code) => {
    const send = jest.fn();
    const notificationUpdate = jest.fn().mockResolvedValue({});
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue({
          ...notificationWith(status),
          task: { ...notificationWith(status).task, version: 2 },
          payload: { taskVersion: 1 },
        }),
        update: notificationUpdate,
      },
    };
    const prisma = {
      notification: {
        findMany: jest.fn().mockResolvedValue([notificationWith(CareTaskStatus.ACTIVE)]),
        updateMany: jest.fn(),
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);

    expect(send).not.toHaveBeenCalled();
    expect(notificationUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          status: NotificationStatus.CANCELED,
          lastErrorCode: code,
        }),
      }),
    );
  });

  it('sends a high-risk notification only after membership, device and preference checks', async () => {
    const send = jest.fn().mockResolvedValue({ providerMessageId: 'provider-message' });
    const outerUpdate = jest.fn().mockResolvedValue({});
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue(notificationWith(CareTaskStatus.ACTIVE)),
        update: jest.fn(),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest.fn().mockResolvedValue([notificationWith(CareTaskStatus.ACTIVE)]),
        updateMany: outerUpdate,
        updateManyAndReturn: startOwned,
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(1);

    expect(transaction.membership.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ role: { not: 'READ_ONLY' } }),
      }),
    );
    expect(send).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ requiresConfirmation: true }),
      }),
    );
    expect(JSON.stringify(send.mock.calls[0])).not.toContain('Medication');
    expect(outerUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: NotificationStatus.SENT }),
      }),
    );
  });

  it.each([false, true])(
    'rechecks each ordinary reminder before merging (one completed: %s)',
    async (completed) => {
      const ids = ['77777777-7777-4777-8777-777777777777', '88888888-8888-4888-8888-888888888888'];
      const send = jest.fn().mockResolvedValue({ providerMessageId: 'merged-message' });
      const outerUpdateMany = jest.fn().mockResolvedValue({ count: 2 });
      const transaction = {
        notification: {
          findUnique: jest.fn((argument: { where: { id: string } }) => ({
            ...notificationWith(CareTaskStatus.ACTIVE),
            id: argument.where.id,
            scheduledAt: new Date('2026-07-18T08:00:30.000Z'),
            task: {
              ...notificationWith(CareTaskStatus.ACTIVE).task,
              taskType: CareTaskType.FEEDING,
              riskLevel: TaskRiskLevel.MEDIUM,
            },
          })),
          update: jest.fn(),
          updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        },
        membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
        notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
      };
      const prisma = {
        notification: {
          findMany: jest
            .fn()
            .mockResolvedValueOnce(ids.map((id) => ({ id })))
            .mockResolvedValueOnce(
              ids.map((id, index) => ({
                id,
                task: {
                  version: 1,
                  status:
                    completed && index === 0 ? CareTaskStatus.COMPLETED : CareTaskStatus.ACTIVE,
                },
              })),
            ),
          updateMany: outerUpdateMany,
          updateManyAndReturn: startOwned,
        },
        $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
        ),
      } as unknown as PrismaService;

      await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(
        completed ? 1 : 2,
      );

      expect(send).toHaveBeenCalledTimes(1);
      if (completed) {
        expect(send).toHaveBeenCalledWith(
          expect.objectContaining({
            data: expect.objectContaining({ notificationId: ids[1] }),
          }),
        );
        expect(outerUpdateMany).toHaveBeenCalledWith(
          expect.objectContaining({
            where: expect.objectContaining({ id: { in: [ids[0]] } }),
            data: expect.objectContaining({ status: NotificationStatus.CANCELED }),
          }),
        );
        return;
      }
      expect(send).toHaveBeenCalledWith(
        expect.objectContaining({ data: { householdId: expect.any(String), merged: true } }),
      );
      expect(outerUpdateMany).toHaveBeenCalledWith(
        expect.objectContaining({ where: expect.objectContaining({ id: { in: ids } }) }),
      );
    },
  );

  it('retries a failed push send by reverting to SCHEDULED when attempts < 5', async () => {
    const send = jest.fn().mockRejectedValue(new Error('network timeout'));
    const outerUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue({
          ...notificationWith(CareTaskStatus.ACTIVE),
          attempts: 2,
          task: {
            ...notificationWith(CareTaskStatus.ACTIVE).task,
            taskType: CareTaskType.FEEDING,
            riskLevel: TaskRiskLevel.MEDIUM,
          },
        }),
        update: jest.fn(),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest.fn().mockResolvedValue([notificationWith(CareTaskStatus.ACTIVE)]),
        updateMany: outerUpdateMany,
        updateManyAndReturn: startOwned,
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);

    expect(outerUpdateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          status: NotificationStatus.SCHEDULED,
          lastErrorCode: 'PROVIDER_ERROR',
          retryAt: expect.any(Date),
        }),
      }),
    );
  });

  it('marks notification as FAILED after 5 attempts', async () => {
    const send = jest.fn().mockRejectedValue(new Error('permanent failure'));
    const outerUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue({
          ...notificationWith(CareTaskStatus.ACTIVE),
          attempts: 4,
          task: {
            ...notificationWith(CareTaskStatus.ACTIVE).task,
            taskType: CareTaskType.FEEDING,
            riskLevel: TaskRiskLevel.MEDIUM,
          },
        }),
        update: jest.fn(),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest.fn().mockResolvedValue([notificationWith(CareTaskStatus.ACTIVE)]),
        updateMany: outerUpdateMany,
        updateManyAndReturn: startOwned,
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);

    expect(outerUpdateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          status: NotificationStatus.FAILED,
          lastErrorCode: 'PROVIDER_ERROR',
        }),
      }),
    );
    expect(outerUpdateMany).not.toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ status: 'SENDING' }),
        data: expect.objectContaining({ status: NotificationStatus.SCHEDULED }),
      }),
    );
  });

  it('is idempotent when claim race loses (updateMany count !== 1)', async () => {
    const send = jest.fn();
    const transaction = {
      notification: {
        findUnique: jest.fn().mockResolvedValue(notificationWith(CareTaskStatus.ACTIVE)),
        update: jest.fn(),
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      notificationPreference: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      notification: {
        findMany: jest.fn().mockResolvedValue([notificationWith(CareTaskStatus.ACTIVE)]),
        updateMany: jest.fn(),
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(new NotificationDeliveryService(prisma, { send }).deliverDue()).resolves.toBe(0);

    expect(send).not.toHaveBeenCalled();
  });
});
