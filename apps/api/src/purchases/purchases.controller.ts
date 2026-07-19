import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { VerifyApplePurchaseDto } from './dto/verify-apple-purchase.dto';
import { PurchasesService } from './purchases.service';

@ApiTags('purchases')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/purchases')
export class PurchasesController {
  constructor(private readonly purchasesService: PurchasesService) {}

  @Get('configuration')
  @ApiOperation({ summary: 'Get StoreKit product identifiers and the household account token' })
  configuration(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.purchasesService.configuration(auth.userId, householdId);
  }

  @Post('apple/verify')
  @ApiOperation({ summary: 'Verify a StoreKit 2 signed transaction and grant household access' })
  verifyApple(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: VerifyApplePurchaseDto,
  ) {
    return this.purchasesService.verifyApple(auth.userId, householdId, body);
  }
}
