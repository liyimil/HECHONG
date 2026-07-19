import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import {
  AppleTransactionVerifier,
  OfficialAppleTransactionVerifier,
} from './apple-transaction.verifier';
import { PurchasesController } from './purchases.controller';
import { PurchasesService } from './purchases.service';

@Module({
  imports: [AuthModule],
  controllers: [PurchasesController],
  providers: [
    PurchasesService,
    { provide: AppleTransactionVerifier, useClass: OfficialAppleTransactionVerifier },
  ],
})
export class PurchasesModule {}
