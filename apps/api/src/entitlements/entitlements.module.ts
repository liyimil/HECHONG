import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { EntitlementsController } from './entitlements.controller';
import { EntitlementsService } from './entitlements.service';
import { InternalEntitlementsController } from './internal-entitlements.controller';

@Module({
  imports: [AuthModule],
  controllers: [EntitlementsController, InternalEntitlementsController],
  providers: [EntitlementsService],
  exports: [EntitlementsService],
})
export class EntitlementsModule {}
