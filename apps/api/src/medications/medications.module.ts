import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { MedicationsController } from './medications.controller';
import { MedicationsService } from './medications.service';
import { EntitlementsModule } from '../entitlements/entitlements.module';

@Module({
  imports: [AuthModule, EntitlementsModule],
  controllers: [MedicationsController],
  providers: [MedicationsService],
})
export class MedicationsModule {}
