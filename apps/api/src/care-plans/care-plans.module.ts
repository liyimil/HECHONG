import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CarePlansController } from './care-plans.controller';
import { CarePlansService } from './care-plans.service';
import { EntitlementsModule } from '../entitlements/entitlements.module';

@Module({
  imports: [AuthModule, EntitlementsModule],
  controllers: [CarePlansController],
  providers: [CarePlansService],
})
export class CarePlansModule {}
