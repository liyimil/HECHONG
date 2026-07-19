import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { RealtimeRelayService } from './realtime-relay.service';
import { SyncGateway } from './sync.gateway';

@Module({
  imports: [AuthModule],
  providers: [SyncGateway, RealtimeRelayService],
})
export class RealtimeModule {}
