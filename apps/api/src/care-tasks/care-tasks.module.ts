import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CareTasksController } from './care-tasks.controller';
import { CareTasksService } from './care-tasks.service';
import { FeatureFlagsModule } from '../feature-flags/feature-flags.module';

@Module({
  imports: [AuthModule, FeatureFlagsModule],
  controllers: [CareTasksController],
  providers: [CareTasksService],
})
export class CareTasksModule {}
