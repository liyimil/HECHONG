import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { PrismaService } from '@hepet/database';

const cleanupIntervalMs = 24 * 60 * 60 * 1000;

@Injectable()
export class DataRetentionService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(DataRetentionService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    await this.cleanup();
    this.timer = setInterval(() => void this.cleanup(), cleanupIntervalMs);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async cleanup(now = new Date()): Promise<number> {
    if (this.running) return 0;
    this.running = true;
    try {
      const ago = (days: number) => new Date(now.getTime() - days * 24 * 60 * 60 * 1000);
      const results = await this.prisma.$transaction([
        this.prisma.verificationChallenge.deleteMany({ where: { expiresAt: { lt: ago(1) } } }),
        this.prisma.oAuthNonceChallenge.deleteMany({ where: { expiresAt: { lt: ago(1) } } }),
        this.prisma.idempotencyRequest.deleteMany({ where: { expiresAt: { lt: now } } }),
        this.prisma.outboxEvent.deleteMany({
          where: { status: 'COMPLETED', processedAt: { lt: ago(30) } },
        }),
        this.prisma.notification.deleteMany({
          where: { status: { in: ['SENT', 'CANCELED', 'FAILED'] }, updatedAt: { lt: ago(90) } },
        }),
        this.prisma.analyticsEvent.deleteMany({ where: { receivedAt: { lt: ago(395) } } }),
        this.prisma.clientErrorEvent.deleteMany({ where: { receivedAt: { lt: ago(30) } } }),
        this.prisma.securityEvent.deleteMany({ where: { occurredAt: { lt: ago(180) } } }),
        this.prisma.rateLimitBucket.deleteMany({ where: { updatedAt: { lt: ago(2) } } }),
        this.prisma.attachment.updateMany({
          where: { status: 'PENDING', createdAt: { lt: ago(1) } },
          data: { status: 'DELETED', deletedAt: now },
        }),
      ]);
      const affected = results.reduce((sum, result) => sum + result.count, 0);
      if (affected > 0) this.logger.log(`Data retention cleanup affected ${affected} rows`);
      return affected;
    } finally {
      this.running = false;
    }
  }
}
