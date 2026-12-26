import { UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '@hepet/database';
import { MetricsService } from './metrics.service';

describe('MetricsService', () => {
  const originalEnv = process.env;

  beforeEach(() => {
    jest.resetModules();
    process.env = {
      ...originalEnv,
      NODE_ENV: 'test',
      DATABASE_URL: 'postgresql://user:pass@localhost:5432/hepet',
      REDIS_URL: 'redis://localhost:6379',
      JWT_ACCESS_SECRET: 'a'.repeat(32),
      JWT_REFRESH_SECRET: 'b'.repeat(32),
      SMS_CODE_SECRET: 'c'.repeat(32),
      INVITATION_TOKEN_SECRET: 'd'.repeat(32),
      PUSH_TOKEN_SECRET: 'e'.repeat(32),
      PUSH_TOKEN_ENCRYPTION_KEY: 'f'.repeat(64),
      INTERNAL_ADMIN_SECRET: 'test-secret-that-is-at-least-32-chars-long',
      RATE_LIMIT_SECRET: 'test-rate-limit-secret-with-at-least-32-characters',
    };
  });

  afterEach(() => {
    process.env = originalEnv;
  });

  describe('assertCredential', () => {
    it('does not throw when the supplied credential matches', () => {
      const prisma = {} as unknown as PrismaService;
      const service = new MetricsService(prisma);

      expect(() =>
        service.assertCredential('test-secret-that-is-at-least-32-chars-long'),
      ).not.toThrow();
    });

    it('throws UnauthorizedException when the credential does not match', () => {
      const prisma = {} as unknown as PrismaService;
      const service = new MetricsService(prisma);

      expect(() => service.assertCredential('wrong-secret-value')).toThrow(UnauthorizedException);
    });

    it('throws UnauthorizedException when the credential is undefined', () => {
      const prisma = {} as unknown as PrismaService;
      const service = new MetricsService(prisma);

      expect(() => service.assertCredential(undefined)).toThrow(UnauthorizedException);
    });

    it('throws UnauthorizedException when the credential is an empty string', () => {
      const prisma = {} as unknown as PrismaService;
      const service = new MetricsService(prisma);

      expect(() => service.assertCredential('')).toThrow(UnauthorizedException);
    });
  });

  describe('render', () => {
    it('queries all operational tables and sets gauges', async () => {
      const careTaskCount = jest.fn().mockResolvedValue(5);
      const outboxEventCount = jest.fn().mockResolvedValue(3);
      const notificationCount = jest.fn().mockResolvedValue(2);
      const deletionRequestCount = jest.fn().mockResolvedValue(1);
      const prisma = {
        careTask: { count: careTaskCount },
        outboxEvent: { count: outboxEventCount },
        notification: { count: notificationCount },
        $queryRaw: jest.fn().mockResolvedValue([
          {
            backlog: 4,
            oldest: 71,
            uncertain: 1,
            sent: 20,
            p95: 32.5,
            valid: 200,
            duplicates: 2,
            high_risk: 1,
          },
        ]),
        deletionRequest: { count: deletionRequestCount },
      } as unknown as PrismaService;

      const service = new MetricsService(prisma);
      const output = await service.render();

      expect(careTaskCount).toHaveBeenCalledWith({ where: { status: 'OVERDUE' } });
      expect(outboxEventCount).toHaveBeenCalledWith({
        where: { status: { in: ['PENDING', 'PROCESSING'] } },
      });
      expect(notificationCount).toHaveBeenCalledWith({ where: { status: 'FAILED' } });
      expect(deletionRequestCount).toHaveBeenCalledWith({ where: { status: 'BLOCKED' } });
      expect(output).toContain('hepet_overdue_tasks 5');
      expect(output).toContain('hepet_outbox_backlog 3');
      expect(output).toContain('hepet_failed_notifications 2');
      expect(output).toContain('hepet_notification_backlog 4');
      expect(output).toContain('hepet_notification_oldest_due_seconds 71');
      expect(output).toContain('hepet_notification_delivery_unknown 1');
      expect(output).toContain('hepet_notification_sent_15m 20');
      expect(output).toContain('hepet_notification_delay_p95_seconds 32.5');
      expect(output).toContain('hepet_valid_primary_records_24h 200');
      expect(output).toContain('hepet_duplicate_primary_records_24h 2');
      expect(output).toContain('hepet_high_risk_duplicate_primary_records_24h 1');
      expect(output).toContain('hepet_blocked_deletions 1');
    });
  });
});
