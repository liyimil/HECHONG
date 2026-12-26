import { createHash, timingSafeEqual } from 'node:crypto';
import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '@hepet/database';
import { collectDefaultMetrics, Counter, Gauge, Histogram, Registry } from 'prom-client';
import { parseEnvironment } from '../config/environment';

@Injectable()
export class MetricsService {
  readonly registry = new Registry();
  readonly duplicateBlocks = new Counter({
    name: 'hepet_completion_duplicates_blocked_total',
    help: 'Direct completion attempts rejected because a valid primary record already exists',
    registers: [this.registry],
  });
  private readonly validPrimary = this.gauge(
    'hepet_valid_primary_records_24h',
    'Currently valid primary records created in the last 24 hours',
  );
  private readonly duplicatePrimary = this.gauge(
    'hepet_duplicate_primary_records_24h',
    'Excess valid primary records created in the last 24 hours',
  );
  private readonly highRiskDuplicates = this.gauge(
    'hepet_high_risk_duplicate_primary_records_24h',
    'Excess valid primary records for high risk tasks created in the last 24 hours',
  );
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
  private readonly dueNotifications = this.gauge(
    'hepet_notification_backlog',
    'Due notifications awaiting delivery, including retries',
  );
  private readonly oldestDue = this.gauge(
    'hepet_notification_oldest_due_seconds',
    'Age of the oldest due unsent reminder',
  );
  private readonly unknownDeliveries = this.gauge(
    'hepet_notification_delivery_unknown',
    'Uncertain provider outcomes requiring review',
  );
  private readonly sentCount = this.gauge(
    'hepet_notification_sent_15m',
    'Provider-accepted notifications in the last 15 minutes',
  );
  private readonly delayP95 = this.gauge(
    'hepet_notification_delay_p95_seconds',
    '15-minute P95 from scheduled time to provider acceptance',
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
    const [overdue, outbox, failed, blocked, [delivery]] = await Promise.all([
      this.prisma.careTask.count({ where: { status: 'OVERDUE' } }),
      this.prisma.outboxEvent.count({ where: { status: { in: ['PENDING', 'PROCESSING'] } } }),
      this.prisma.notification.count({ where: { status: 'FAILED' } }),
      this.prisma.deletionRequest.count({ where: { status: 'BLOCKED' } }),
      this.prisma.$queryRaw<
        Array<{
          backlog: number;
          oldest: number;
          uncertain: number;
          sent: number;
          p95: number;
          valid: number;
          duplicates: number;
          high_risk: number;
        }>
      >`
        SELECT * FROM (
          SELECT count(*)::int AS backlog,
            coalesce(extract(epoch FROM now() - min(scheduled_at)), 0)::float8 AS oldest
          FROM notifications
          WHERE status IN ('SCHEDULED', 'CLAIMED', 'SENDING') AND scheduled_at <= now()
        ) due CROSS JOIN (
          SELECT count(*)::int AS uncertain FROM notifications
          WHERE status = 'FAILED' AND last_error_code = 'DELIVERY_UNKNOWN'
        ) unknowns CROSS JOIN (
          SELECT count(*)::int AS sent,
            coalesce(percentile_disc(0.95) WITHIN GROUP (
              ORDER BY greatest(0, extract(epoch FROM sent_at - scheduled_at))
            ), 0)::float8 AS p95
          FROM notifications
          WHERE status = 'SENT' AND sent_at BETWEEN now() - interval '15 minutes' AND now()
        ) recent CROSS JOIN (
          SELECT count(*)::int AS valid,
            count(*) FILTER (WHERE duplicate)::int AS duplicates,
            count(*) FILTER (WHERE duplicate AND risk_level = 'HIGH')::int AS high_risk
          FROM (
            SELECT t.risk_level, EXISTS (
              SELECT 1 FROM care_records prior
              WHERE prior.task_id = r.task_id
                AND prior.type IN ('COMPLETION','CORRECTION') AND prior.validity = 'VALID'
                AND (prior.created_at, prior.id) < (r.created_at, r.id)
            ) AS duplicate
            FROM care_records r JOIN care_tasks t ON t.id = r.task_id
            WHERE r.created_at BETWEEN now() - interval '24 hours' AND now()
              AND r.type IN ('COMPLETION','CORRECTION') AND r.validity = 'VALID'
          ) facts
        ) integrity
      `,
    ]);
    if (!delivery) throw new Error('Missing delivery aggregates');
    this.overdueTasks.set(overdue);
    this.outboxBacklog.set(outbox);
    this.failedNotifications.set(failed);
    this.dueNotifications.set(delivery.backlog);
    this.oldestDue.set(delivery.oldest);
    this.unknownDeliveries.set(delivery.uncertain);
    this.sentCount.set(delivery.sent);
    this.delayP95.set(delivery.p95);
    this.validPrimary.set(delivery.valid);
    this.duplicatePrimary.set(delivery.duplicates);
    this.highRiskDuplicates.set(delivery.high_risk);
    this.blockedDeletions.set(blocked);
    return this.registry.metrics();
  }

  private gauge(name: string, help: string): Gauge {
    return new Gauge({ name, help, registers: [this.registry] });
  }
}
