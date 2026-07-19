import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { OutboxStatus, Prisma, PrismaService } from '@hepet/database';
import { SyncGateway } from './sync.gateway';

@Injectable()
export class RealtimeRelayService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(RealtimeRelayService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly gateway: SyncGateway,
  ) {}

  onModuleInit(): void {
    if (process.env.NODE_ENV === 'test') return;
    void this.relayPending();
    this.timer = setInterval(() => void this.relayPending(), 500);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async relayPending(now = new Date()): Promise<number> {
    if (this.running) return 0;
    this.running = true;
    try {
      const events = await this.prisma.outboxEvent.findMany({
        where: {
          status: OutboxStatus.PENDING,
          availableAt: { lte: now },
          NOT: { eventType: { startsWith: 'NOTIFICATION_' } },
        },
        orderBy: { createdAt: 'asc' },
        take: 100,
      });
      let relayed = 0;
      for (const event of events) {
        const claimed = await this.prisma.outboxEvent.updateMany({
          where: { id: event.id, status: OutboxStatus.PENDING },
          data: { status: OutboxStatus.PROCESSING, attempts: { increment: 1 } },
        });
        if (claimed.count !== 1) continue;
        try {
          const payload = this.objectPayload(event.payload);
          const householdId = this.stringValue(payload.householdId);
          const cursor = this.stringValue(payload.changeSequence);
          if (householdId && cursor) {
            this.gateway.emitHouseholdChanged(householdId, cursor);
            const targetUserId = this.stringValue(payload.targetUserId);
            if (event.eventType === 'MEMBERSHIP_REVOKED' && targetUserId) {
              await this.gateway.revokeUser(householdId, targetUserId);
            }
          }
          await this.prisma.outboxEvent.update({
            where: { id: event.id },
            data: { status: OutboxStatus.COMPLETED, processedAt: new Date() },
          });
          relayed += 1;
        } catch (error) {
          await this.prisma.outboxEvent.update({
            where: { id: event.id },
            data: {
              status: OutboxStatus.PENDING,
              availableAt: new Date(Date.now() + 5_000),
            },
          });
          this.logger.error(`Realtime outbox relay failed for ${event.id}`, {
            exceptionName: error instanceof Error ? error.name : 'UnknownException',
          });
        }
      }
      return relayed;
    } finally {
      this.running = false;
    }
  }

  private objectPayload(value: Prisma.JsonValue): Record<string, Prisma.JsonValue | undefined> {
    return value && typeof value === 'object' && !Array.isArray(value) ? value : {};
  }

  private stringValue(value: Prisma.JsonValue | undefined): string | null {
    return typeof value === 'string' ? value : null;
  }
}
