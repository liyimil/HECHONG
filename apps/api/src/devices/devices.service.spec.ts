import { PrismaService } from '@hepet/database';
import { DevicesService } from './devices.service';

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

describe('DevicesService', () => {
  it('stores only encrypted and keyed forms of a push registration id', async () => {
    const userId = '11111111-1111-4111-8111-111111111111';
    const deviceId = '22222222-2222-4222-8222-222222222222';
    const registrationId = 'jpush-registration-id-123456';
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const transaction = {
      device: {
        findFirst: jest.fn().mockResolvedValue({ id: deviceId }),
        updateMany,
      },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await new DevicesService(prisma).register(userId, deviceId, {
      requestId: '33333333-3333-4333-8333-333333333333',
      platform: 'ANDROID',
      provider: 'JPUSH',
      registrationId,
    });
    const data = (updateMany.mock.calls[0]?.[0] as { data: Record<string, unknown> }).data;

    expect(data.pushTokenHash).not.toBe(registrationId);
    expect(data.pushTokenEncrypted).not.toBe(registrationId);
    expect(JSON.stringify(data)).not.toContain(registrationId);
    expect(JSON.stringify(transaction.auditLog.create.mock.calls[0]?.[0])).not.toContain(
      registrationId,
    );
  });

  it('revokes another device and clears both refresh and push credentials', async () => {
    const userId = '11111111-1111-4111-8111-111111111111';
    const currentDeviceId = '22222222-2222-4222-8222-222222222222';
    const targetDeviceId = '33333333-3333-4333-8333-333333333333';
    const update = jest.fn().mockResolvedValue({});
    const transaction = {
      device: {
        findFirst: jest.fn().mockResolvedValue({ id: targetDeviceId, revokedAt: null }),
        update,
      },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await new DevicesService(prisma).revokeOther(
      userId,
      currentDeviceId,
      targetDeviceId,
      '44444444-4444-4444-8444-444444444444',
    );

    expect(update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          refreshTokenHash: null,
          pushTokenHash: null,
          pushTokenEncrypted: null,
        }),
      }),
    );
  });
});
