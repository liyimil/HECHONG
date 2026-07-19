import { MiddlewareConsumer, Module, type NestModule } from '@nestjs/common';
import { DatabaseModule } from '@hepet/database';
import { AuthModule } from './auth/auth.module';
import { HouseholdsModule } from './households/households.module';
import { PetsModule } from './pets/pets.module';
import { HealthController } from './health/health.controller';
import { RequestIdMiddleware } from './common/middleware/request-id.middleware';
import { CarePlansModule } from './care-plans/care-plans.module';
import { CareTasksModule } from './care-tasks/care-tasks.module';
import { CareRecordsModule } from './care-records/care-records.module';
import { InvitationsModule } from './invitations/invitations.module';
import { MembersModule } from './members/members.module';
import { SyncModule } from './sync/sync.module';
import { RealtimeModule } from './realtime/realtime.module';
import { NotificationsModule } from './notifications/notifications.module';
import { DevicesModule } from './devices/devices.module';
import { MedicationsModule } from './medications/medications.module';
import { EntitlementsModule } from './entitlements/entitlements.module';
import { ExportsModule } from './exports/exports.module';
import { AccountModule } from './account/account.module';
import { PurchasesModule } from './purchases/purchases.module';
import { SecurityModule } from './security/security.module';
import { AnalyticsModule } from './analytics/analytics.module';
import { ObservabilityModule } from './observability/observability.module';
import { RequestMetricsMiddleware } from './observability/request-metrics.middleware';
import { AttachmentsModule } from './attachments/attachments.module';
import { DashboardModule } from './dashboard/dashboard.module';
import { FeatureFlagsModule } from './feature-flags/feature-flags.module';

@Module({
  imports: [
    DatabaseModule,
    SecurityModule,
    ObservabilityModule,
    AuthModule,
    HouseholdsModule,
    PetsModule,
    CarePlansModule,
    CareTasksModule,
    CareRecordsModule,
    InvitationsModule,
    MembersModule,
    SyncModule,
    RealtimeModule,
    NotificationsModule,
    DevicesModule,
    MedicationsModule,
    EntitlementsModule,
    ExportsModule,
    AccountModule,
    PurchasesModule,
    AnalyticsModule,
    AttachmentsModule,
    DashboardModule,
    FeatureFlagsModule,
  ],
  controllers: [HealthController],
})
export class AppModule implements NestModule {
  configure(consumer: MiddlewareConsumer): void {
    consumer.apply(RequestIdMiddleware, RequestMetricsMiddleware).forRoutes('*');
  }
}
