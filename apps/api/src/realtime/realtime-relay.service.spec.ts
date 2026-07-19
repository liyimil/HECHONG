import { OutboxStatus, PrismaService } from '@hepet/database';
import { RealtimeRelayService } from './realtime-relay.service';
import type { SyncGateway } from './sync.gateway';

describe('RealtimeRelayService', () => {
  it('emits only a household id and cursor hint, then completes the outbox row', async () => {
    const emitHouseholdChanged = jest.fn();
    const revokeUser = jest.fn().mockResolvedValue(undefined);
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const update = jest.fn().mockResolvedValue({});
    const prisma = {
      outboxEvent: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: '11111111-1111-4111-8111-111111111111',
            eventType: 'CARE_TASK_COMPLETED',
            payload: {
              householdId: '22222222-2222-4222-8222-222222222222',
              changeSequence: '42',
              taskId: '33333333-3333-4333-8333-333333333333',
            },
            status: OutboxStatus.PENDING,
            attempts: 0,
            availableAt: new Date(),
            processedAt: null,
            createdAt: new Date(),
          },
        ]),
        updateMany,
        update,
      },
    } as unknown as PrismaService;
    const gateway = { emitHouseholdChanged, revokeUser } as unknown as SyncGateway;

    await expect(new RealtimeRelayService(prisma, gateway).relayPending()).resolves.toBe(1);

    expect(emitHouseholdChanged).toHaveBeenCalledWith('22222222-2222-4222-8222-222222222222', '42');
    expect(emitHouseholdChanged.mock.calls[0]).toHaveLength(2);
    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: expect.objectContaining({ status: OutboxStatus.PENDING }) }),
    );
    expect(update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: OutboxStatus.COMPLETED }),
      }),
    );
  });
});
