import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CareRecordsController } from './care-records.controller';
import { CareRecordsService } from './care-records.service';

@Module({
  imports: [AuthModule],
  controllers: [CareRecordsController],
  providers: [CareRecordsService],
})
export class CareRecordsModule {}
