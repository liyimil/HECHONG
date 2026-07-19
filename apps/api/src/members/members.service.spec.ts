import { ForbiddenException } from '@nestjs/common';
import { MembershipRole, MembershipStatus, PrismaService } from '@hepet/database';
import { MembersService } from './members.service';

const actorUserId = '11111111-1111-4111-8111-111111111111';
const targetUserId = '22222222-2222-4222-8222-222222222222';
const householdId = '33333333-3333-4333-8333-333333333333';

function transactionFor(actorRole: MembershipRole, targetRole: MembershipRole) {
  const target = {
    id: '44444444-4444-4444-8444-444444444444',
    userId: targetUserId,
    householdId,
    role: targetRole,
    status: MembershipStatus.ACTIVE,
    version: 1,
    revokedAt: null,
  };
  return {
    membership: {
      findFirst: jest
        .fn()
        .mockResolvedValueOnce({ id: 'actor-membership', role: actorRole })
        .mockResolvedValueOnce(target),
      updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      findUniqueOrThrow: jest.fn().mockResolvedValue({
        ...target,
        status: MembershipStatus.REVOKED,
        version: 2,
        revokedAt: new Date('2026-07-18T10:00:00.000Z'),
      }),
    },
    idempotencyRequest: {
      findUnique: jest.fn().mockResolvedValue(null),
      create: jest.fn().mockResolvedValue({}),
    },
    household: { update: jest.fn().mockResolvedValue({ changeSeq: 5n }) },
    changeEvent: { create: jest.fn().mockResolvedValue({}) },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
    outboxEvent: { create: jest.fn().mockResolvedValue({}) },
  };
}

function serviceWith(transaction: ReturnType<typeof transactionFor>) {
  const prisma = {
    $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
      callback(transaction),
    ),
  } as unknown as PrismaService;
  return new MembersService(prisma);
}

describe('MembersService', () => {
  it('lets the creator revoke a regular member and emits immediate permission change events', async () => {
    jest.useFakeTimers().setSystemTime(new Date('2026-07-18T10:00:00.000Z'));
    const transaction = transactionFor(MembershipRole.CREATOR, MembershipRole.MEMBER);

    const result = await serviceWith(transaction).revoke(actorUserId, householdId, targetUserId, {
      requestId: '55555555-5555-4555-8555-555555555555',
      expectedVersion: 1,
    });

    expect(result.status).toBe(MembershipStatus.REVOKED);
    expect(transaction.membership.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ status: MembershipStatus.ACTIVE, version: 1 }),
      }),
    );
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
    jest.useRealTimers();
  });

  it('does not let an administrator remove another administrator', async () => {
    const transaction = transactionFor(MembershipRole.ADMIN, MembershipRole.ADMIN);

    await expect(
      serviceWith(transaction).revoke(actorUserId, householdId, targetUserId, {
        requestId: '66666666-6666-4666-8666-666666666666',
        expectedVersion: 1,
      }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(transaction.membership.updateMany).not.toHaveBeenCalled();
  });
});
