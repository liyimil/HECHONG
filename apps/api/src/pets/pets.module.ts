import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { PetsController } from './pets.controller';
import { PetsService } from './pets.service';
import { EntitlementsModule } from '../entitlements/entitlements.module';

@Module({
  imports: [AuthModule, EntitlementsModule],
  controllers: [PetsController],
  providers: [PetsService],
})
export class PetsModule {}
