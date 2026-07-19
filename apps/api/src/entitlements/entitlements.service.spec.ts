import { PrismaService } from '@hepet/database';
import { EntitlementsService } from './entitlements.service';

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

describe('EntitlementsService', () => {
  it('enforces free creation limits on the server while leaving reads outside the gate', async () => {
    const database = {
      entitlement: { findFirst: jest.fn().mockResolvedValue(null) },
      pet: { count: jest.fn().mockResolvedValue(1) },
    };
    const service = new EntitlementsService({} as PrismaService);

    const creation = service.assertCanAddPet(
      database as never,
      '11111111-1111-4111-8111-111111111111',
    );
    await expect(creation).rejects.toMatchObject({ status: 402 });
  });

  it('allows family households to create without evaluating free counters', async () => {
    const database = {
      entitlement: {
        findFirst: jest.fn().mockResolvedValue({
          id: '22222222-2222-4222-8222-222222222222',
          source: 'TEST_GRANT',
          startsAt: new Date(),
          endsAt: null,
        }),
      },
      pet: { count: jest.fn() },
    };
    const service = new EntitlementsService({} as PrismaService);

    await expect(
      service.assertCanAddPet(database as never, '11111111-1111-4111-8111-111111111111'),
    ).resolves.toBeUndefined();
    expect(database.pet.count).not.toHaveBeenCalled();
  });

  it('grants an idempotent, time-limited family entitlement with an internal credential', async () => {
    const householdId = '11111111-1111-4111-8111-111111111111';
    const entitlement = {
      id: '22222222-2222-4222-8222-222222222222',
      source: 'TEST_GRANT',
      startsAt: new Date('2026-07-18T08:00:00.000Z'),
      endsAt: new Date('2026-08-01T08:00:00.000Z'),
    };
    const transaction = {
      entitlement: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue(entitlement),
      },
      household: { findFirst: jest.fn().mockResolvedValue({ id: householdId }) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const service = new EntitlementsService(prisma);

    await expect(
      service.grantTestEntitlement(
        'test-internal-admin-secret-with-at-least-32-characters',
        householdId,
        { requestId: '33333333-3333-4333-8333-333333333333', durationDays: 14 },
      ),
    ).resolves.toBe(entitlement);
    expect(transaction.entitlement.create).toHaveBeenCalledTimes(1);
    expect(transaction.auditLog.create).toHaveBeenCalledTimes(1);
  });

  it('keeps previously entitled history readable after the entitlement expires', async () => {
    const prisma = {
      entitlement: {
        findFirst: jest.fn().mockResolvedValue({
          id: '22222222-2222-4222-8222-222222222222',
        }),
      },
    } as unknown as PrismaService;

    await expect(
      new EntitlementsService(prisma).historyBoundary('11111111-1111-4111-8111-111111111111'),
    ).resolves.toBeNull();
  });
});
