import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { Queue, Worker as BullWorker, type ConnectionOptions, type Job } from 'bullmq';
import { PrismaService } from '@hepet/database';
import { NotificationDeliveryService } from './notification-delivery.service';

const queueName = 'hepet-notifications';
const rebuildIntervalMs = 60_000;

@Injectable()
export class NotificationQueueService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(NotificationQueueService.name);
  private queue?: Queue;
  private worker?: BullWorker;
  private timer?: NodeJS.Timeout;
  private rebuilding = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly delivery: NotificationDeliveryService,
  ) {}

  async onModuleInit(): Promise<void> {
    if (process.env.NODE_ENV === 'test') return;
    const connection = this.connection(process.env.REDIS_URL);
    this.queue = new Queue(queueName, { connection });
    this.worker = new BullWorker(
      queueName,
      async () => {
        await this.delivery.deliverDue(new Date());
      },
      { connection, concurrency: 8 },
    );
    this.worker.on('failed', (job: Job | undefined, error: Error) => {
      this.logger.error(`Notification queue job ${job?.id ?? 'unknown'} failed`, error.name);
    });
    await this.rebuild();
    this.timer = setInterval(() => void this.rebuild(), rebuildIntervalMs);
    this.timer.unref();
    this.logger.log('BullMQ notification queue is ready');
  }

  async onModuleDestroy(): Promise<void> {
    if (this.timer) clearInterval(this.timer);
    await this.worker?.close();
    await this.queue?.close();
  }

  async rebuild(now = new Date()): Promise<number> {
    if (!this.queue || this.rebuilding) return 0;
    this.rebuilding = true;
    try {
      const horizon = new Date(now.getTime() + 24 * 60 * 60 * 1000);
      const notifications = await this.prisma.notification.findMany({
        where: { status: 'SCHEDULED', scheduledAt: { lte: horizon } },
        orderBy: { scheduledAt: 'asc' },
        select: { id: true, scheduledAt: true },
      });
      let added = 0;
      for (const notification of notifications) {
        const jobId = `notification-${notification.id}`;
        const targetAt = notification.scheduledAt.getTime();
        const existing = await this.queue.getJob(jobId);
        if (existing) {
          const existingTarget = existing.timestamp + existing.delay;
          const state = await existing.getState();
          if (Math.abs(existingTarget - targetAt) <= 1_000 || state === 'active') continue;
          await existing.remove();
        }
        await this.queue.add(
          'deliver-notification',
          { notificationId: notification.id },
          {
            jobId,
            delay: Math.max(0, targetAt - now.getTime()),
            attempts: 3,
            backoff: { type: 'exponential', delay: 5_000 },
            removeOnComplete: true,
            removeOnFail: false,
          },
        );
        added += 1;
      }
      return added;
    } finally {
      this.rebuilding = false;
    }
  }

  private connection(value: string | undefined): ConnectionOptions {
    if (!value) throw new Error('REDIS_URL is required for the notification queue');
    const url = new URL(value);
    if (!['redis:', 'rediss:'].includes(url.protocol)) throw new Error('REDIS_URL is invalid');
    return {
      host: url.hostname,
      port: Number(url.port || 6379),
      ...(url.username ? { username: decodeURIComponent(url.username) } : {}),
      ...(url.password ? { password: decodeURIComponent(url.password) } : {}),
      ...(url.pathname.length > 1 ? { db: Number(url.pathname.slice(1)) } : {}),
      ...(url.protocol === 'rediss:' ? { tls: {} } : {}),
    };
  }
}
