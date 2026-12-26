import { GoneException } from '@nestjs/common';
import { PrismaService } from '@hepet/database';
import { SyncService } from './sync.service';

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';

describe('SyncService', () => {
  it('distinguishes revoked access from an unrelated route error', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue(null) },
    } as unknown as PrismaService;
    await expect(new SyncService(prisma).changes(userId, householdId, {})).rejects.toMatchObject({
      response: { code: 'HOUSEHOLD_NOT_VISIBLE' },
    });
  });

  it('requests a snapshot when all retained events are gone', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      household: { findUnique: jest.fn().mockResolvedValue({ changeSeq: 8n }) },
      changeEvent: {
        findFirst: jest.fn().mockResolvedValue(null),
        findMany: jest.fn().mockResolvedValue([]),
      },
    } as unknown as PrismaService;
    const service = new SyncService(prisma);
    await expect(service.changes(userId, householdId, { after: '7' })).rejects.toMatchObject({
      response: { code: 'SYNC_CURSOR_EXPIRED' },
    });
    await expect(service.changes(userId, householdId, { after: '8' })).resolves.toMatchObject({
      hasMore: false,
      nextCursor: '8',
    });
  });
  it('returns ordered events and string cursors without BigInt serialization loss', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      household: { findUnique: jest.fn().mockResolvedValue({ changeSeq: 3n }) },
      changeEvent: {
        findFirst: jest.fn().mockResolvedValue({ seq: 1n }),
        findMany: jest.fn().mockResolvedValue([
          {
            seq: 2n,
            resourceType: 'CARE_TASK',
            resourceId: '33333333-3333-4333-8333-333333333333',
            resourceVer: 2,
            changeType: 'COMPLETED',
            createdAt: new Date('2026-07-18T08:03:00.000Z'),
          },
          {
            seq: 3n,
            resourceType: 'MEMBERSHIP',
            resourceId: '44444444-4444-4444-8444-444444444444',
            resourceVer: 1,
            changeType: 'JOINED',
            createdAt: new Date('2026-07-18T08:04:00.000Z'),
          },
        ]),
      },
    } as unknown as PrismaService;

    const response = await new SyncService(prisma).changes(userId, householdId, {
      after: '1',
      limit: 100,
    });

    expect(response.events.map((event) => event.seq)).toEqual(['2', '3']);
    expect(response.nextCursor).toBe('3');
    expect(response.hasMore).toBe(false);
  });

  it('requires a fresh snapshot when retention has created a cursor gap', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      household: { findUnique: jest.fn().mockResolvedValue({ changeSeq: 8n }) },
      changeEvent: {
        findFirst: jest.fn().mockResolvedValue({ seq: 5n }),
      },
    } as unknown as PrismaService;

    await expect(
      new SyncService(prisma).changes(userId, householdId, { after: '1' }),
    ).rejects.toBeInstanceOf(GoneException);
  });

  it('snapshot limits records per task to prevent unbounded loading', async () => {
    const taskFindMany = jest.fn().mockResolvedValue([]);
    const prisma = {
      household: {
        findUnique: jest.fn().mockResolvedValue({
          id: householdId,
          name: 'Test',
          version: 1,
          changeSeq: 5n,
          updatedAt: new Date(),
        }),
      },
      membership: {
        findFirst: jest.fn().mockResolvedValue({ id: 'membership' }),
        findMany: jest.fn().mockResolvedValue([]),
      },
      pet: { findMany: jest.fn().mockResolvedValue([]) },
      carePlan: { findMany: jest.fn().mockResolvedValue([]) },
      careTask: { findMany: taskFindMany },
      $transaction: jest.fn((callback: (tx: unknown) => Promise<unknown>) => callback(prisma)),
    } as unknown as PrismaService;

    await new SyncService(prisma).snapshot(userId, householdId);

    expect(taskFindMany).toHaveBeenCalledWith(
      expect.objectContaining({
        include: expect.objectContaining({
          records: expect.objectContaining({
            take: 50,
            orderBy: { createdAt: 'desc' },
          }),
        }),
      }),
    );
  });
});
