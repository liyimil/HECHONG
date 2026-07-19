import { createHash, timingSafeEqual } from 'node:crypto';
import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '@hepet/database';
import { collectDefaultMetrics, Gauge, Histogram, Registry } from 'prom-client';
import { parseEnvironment } from '../config/environment';

@Injectable()
export class MetricsService {
  readonly registry = new Registry();
  readonly httpDuration = new Histogram({
    name: 'hepet_http_request_duration_seconds',
    help: 'HTTP request latency by normalized route',
    labelNames: ['method', 'route', 'status'] as const,
    buckets: [0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2, 3, 5],
    registers: [this.registry],
  });
  private readonly overdueTasks = this.gauge(
    'hepet_overdue_tasks',
    'Concrete care tasks currently overdue',
  );
  private readonly outboxBacklog = this.gauge(
    'hepet_outbox_backlog',
    'Pending or processing outbox events',
  );
  private readonly failedNotifications = this.gauge(
    'hepet_failed_notifications',
    'Notifications in a failed state',
  );
  private readonly blockedDeletions = this.gauge(
    'hepet_blocked_deletions',
    'Deletion requests requiring operator intervention',
  );
  private readonly internalSecret = parseEnvironment().INTERNAL_ADMIN_SECRET;

  constructor(private readonly prisma: PrismaService) {
    collectDefaultMetrics({ register: this.registry, prefix: 'hepet_process_' });
  }

  assertCredential(supplied: string | undefined): void {
    const expected = createHash('sha256').update(this.internalSecret).digest();
    const actual = createHash('sha256')
      .update(supplied ?? '')
      .digest();
    if (!timingSafeEqual(expected, actual)) throw new UnauthorizedException();
  }

  async render(): Promise<string> {
    const [overdue, outbox, failed, blocked] = await Promise.all([
      this.prisma.careTask.count({ where: { status: 'OVERDUE' } }),
      this.prisma.outboxEvent.count({ where: { status: { in: ['PENDING', 'PROCESSING'] } } }),
      this.prisma.notification.count({ where: { status: 'FAILED' } }),
      this.prisma.deletionRequest.count({ where: { status: 'BLOCKED' } }),
    ]);
    this.overdueTasks.set(overdue);
    this.outboxBacklog.set(outbox);
    this.failedNotifications.set(failed);
    this.blockedDeletions.set(blocked);
    return this.registry.metrics();
  }

  private gauge(name: string, help: string): Gauge {
    return new Gauge({ name, help, registers: [this.registry] });
  }
}
