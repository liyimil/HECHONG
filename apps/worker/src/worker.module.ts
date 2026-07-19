import { Module } from '@nestjs/common';
import { DatabaseModule, PrismaService } from '@hepet/database';
import { WorkerService } from './worker.service';
import { NotificationSchedulerService } from './notification-scheduler.service';
import { DevelopmentPushProvider, UnconfiguredPushProvider } from './development-push.provider';
import { NotificationDeliveryService } from './notification-delivery.service';
import { PushProvider } from './push.provider';
import { DeletionProcessorService } from './deletion-processor.service';
import { DataRetentionService } from './data-retention.service';
import { ObjectCleanupService } from './object-cleanup.service';
import { JPushProvider } from './jpush.provider';
import { NotificationQueueService } from './notification-queue.service';

@Module({
  imports: [DatabaseModule],
  providers: [
    WorkerService,
    NotificationSchedulerService,
    NotificationDeliveryService,
    DeletionProcessorService,
    DataRetentionService,
    ObjectCleanupService,
    NotificationQueueService,
    {
      provide: PushProvider,
      inject: [PrismaService],
      useFactory: (prisma: PrismaService) => {
        if (process.env.NODE_ENV !== 'production') return new DevelopmentPushProvider();
        const appKey = process.env.JPUSH_APP_KEY;
        const masterSecret = process.env.JPUSH_MASTER_SECRET;
        const encryptionKey = process.env.PUSH_TOKEN_ENCRYPTION_KEY;
        return appKey && masterSecret && encryptionKey
          ? new JPushProvider(prisma, appKey, masterSecret, encryptionKey)
          : new UnconfiguredPushProvider();
      },
    },
  ],
})
export class WorkerModule {}
