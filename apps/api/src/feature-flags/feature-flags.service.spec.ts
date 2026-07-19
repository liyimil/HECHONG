import { PrismaService } from '@hepet/database';
import { FeatureFlagsService } from './feature-flags.service';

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

describe('FeatureFlagsService', () => {
  it('applies user override before household and global safety switches', async () => {
    const database = {
      featureFlag: {
        findMany: jest.fn().mockResolvedValue([
          { scopeKey: 'test:GLOBAL:*', enabled: false },
          {
            scopeKey: 'test:HOUSEHOLD:22222222-2222-4222-8222-222222222222',
            enabled: false,
          },
          {
            scopeKey: 'test:USER:11111111-1111-4111-8111-111111111111',
            enabled: true,
          },
        ]),
      },
    };
    const service = new FeatureFlagsService({} as PrismaService);

    await expect(
      service.isEnabled(
        database as never,
        'EXTRA_EXECUTION',
        '11111111-1111-4111-8111-111111111111',
        '22222222-2222-4222-8222-222222222222',
      ),
    ).resolves.toBe(true);
  });

  it('writes an audited global kill switch with the internal credential', async () => {
    const flag = {
      id: '33333333-3333-4333-8333-333333333333',
      key: 'EXTRA_EXECUTION',
      scopeKey: 'test:GLOBAL:*',
      enabled: false,
    };
    const transaction = {
      featureFlag: { upsert: jest.fn().mockResolvedValue(flag) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(
      new FeatureFlagsService(prisma).set(
        'test-internal-admin-secret-with-at-least-32-characters',
        'EXTRA_EXECUTION',
        {
          requestId: '44444444-4444-4444-8444-444444444444',
          enabled: false,
          scope: 'GLOBAL',
        },
      ),
    ).resolves.toBe(flag);
    expect(transaction.auditLog.create).toHaveBeenCalledTimes(1);
  });
});
