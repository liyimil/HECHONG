import { Body, Controller, Headers, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import { GrantTestEntitlementDto } from './dto/grant-test-entitlement.dto';
import { EntitlementsService } from './entitlements.service';

@ApiExcludeController()
@Controller('internal/households/:householdId/test-entitlement')
export class InternalEntitlementsController {
  constructor(private readonly entitlementsService: EntitlementsService) {}

  @Post()
  grant(
    @Headers('x-internal-admin-secret') secret: string | undefined,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: GrantTestEntitlementDto,
  ) {
    return this.entitlementsService.grantTestEntitlement(secret, householdId, body);
  }
}
