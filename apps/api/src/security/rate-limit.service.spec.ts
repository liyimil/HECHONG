import { PrismaService } from '@hepet/database';
import { RateLimitService } from './rate-limit.service';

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

describe('RateLimitService', () => {
  it('records a keyed security event and rejects a distributed fixed-window overflow', async () => {
    const prisma = {
      $queryRaw: jest.fn().mockResolvedValue([{ count: 6 }]),
      securityEvent: { create: jest.fn().mockResolvedValue({}) },
    } as unknown as PrismaService;

    await expect(
      new RateLimitService(prisma).consume('sms:203.0.113.9', 5, 60),
    ).rejects.toMatchObject({
      status: 429,
    });
    const stored = (prisma.securityEvent.create as jest.Mock).mock.calls[0]?.[0] as {
      data: { keyHash: string };
    };
    expect(stored.data.keyHash).not.toContain('203.0.113.9');
  });
});
