import { MembershipRole, MembershipStatus, PrismaService } from '@hepet/database';
import { invitationDigest } from './invitation.crypto';
import { InvitationsService } from './invitations.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

Object.assign(process.env, {
  NODE_ENV: 'test',
  DATABASE_URL: 'postgresql://test:test@localhost:5432/hepet_test',
  REDIS_URL: 'redis://localhost:6379',
  JWT_ACCESS_SECRET: 'test-access-secret-with-at-least-32-characters',
  JWT_REFRESH_SECRET: 'test-refresh-secret-with-at-least-32-characters',
  SMS_CODE_SECRET: 'test-sms-secret-with-at-least-32-characters',
  INVITATION_TOKEN_SECRET: 'test-invitation-secret-with-at-least-32-characters',
  PUSH_TOKEN_SECRET: 'test-push-token-secret-with-at-least-32-characters',
  PUSH_TOKEN_ENCRYPTION_KEY: '0'.repeat(64),
  INTERNAL_ADMIN_SECRET: 'test-internal-admin-secret-with-at-least-32-characters',
  RATE_LIMIT_SECRET: 'test-rate-limit-secret-with-at-least-32-characters',
});

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';
const invitationId = '33333333-3333-4333-8333-333333333333';

describe('InvitationsService', () => {
  it('returns raw credentials once while persisting only keyed digests', async () => {
    const invitationCreate = jest.fn((argument: { data: Record<string, unknown> }) => ({
      id: invitationId,
      role: MembershipRole.MEMBER,
      expiresAt: argument.data.expiresAt as Date,
      maxUses: 1,
      ...argument.data,
    }));
    const transaction = {
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.CREATOR }) },
      invitation: { create: invitationCreate, findUnique: jest.fn().mockResolvedValue(null) },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 2n }) },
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
      assertCanAddMember: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService;
    const response = await new InvitationsService(prisma, entitlement).create(userId, householdId, {
      requestId: '44444444-4444-4444-8444-444444444444',
      role: 'MEMBER',
    });
    const createData = invitationCreate.mock.calls[0]?.[0].data;

    expect(typeof response.token).toBe('string');
    expect(response.code).toMatch(/^\d{6}$/);
    expect(createData?.tokenHash).not.toBe(response.token);
    expect(createData?.codeHash).not.toBe(response.code);
    if (typeof response.token !== 'string') throw new Error('Invitation token must be a string');
    expect(JSON.stringify(createData)).not.toContain(`"${response.token}"`);
    const cache = JSON.stringify(transaction.idempotencyRequest.create.mock.calls);
    expect(cache).not.toContain(response.token);
    expect(cache).not.toContain(JSON.stringify(response.code));
  });

  it('atomically consumes a valid invitation and activates membership', async () => {
    const token = 'a-valid-invitation-token-with-enough-entropy';
    const membershipUpsert = jest.fn().mockResolvedValue({
      id: '55555555-5555-4555-8555-555555555555',
      role: MembershipRole.MEMBER,
      status: MembershipStatus.ACTIVE,
      version: 1,
    });
    const invitationFind = jest.fn().mockResolvedValue({
      id: invitationId,
      householdId,
      role: MembershipRole.MEMBER,
      expiresAt: new Date(Date.now() + 60_000),
      revokedAt: null,
      usedCount: 0,
      maxUses: 1,
      household: { id: householdId, name: 'Home', pets: [] },
    });
    const transaction = {
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      invitation: {
        findFirst: invitationFind,
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      membership: {
        findUnique: jest.fn().mockResolvedValue(null),
        upsert: membershipUpsert,
      },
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
      assertCanAddMember: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService;
    const response = await new InvitationsService(prisma, entitlement).accept(userId, {
      requestId: '66666666-6666-4666-8666-666666666666',
      token,
    });

    expect(response.alreadyMember).toBe(false);
    expect(invitationFind).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          tokenHash: invitationDigest(process.env.INVITATION_TOKEN_SECRET ?? '', token),
        },
      }),
    );
    expect(membershipUpsert).toHaveBeenCalledWith(
      expect.objectContaining({ create: expect.objectContaining({ role: MembershipRole.MEMBER }) }),
    );
  });
});
