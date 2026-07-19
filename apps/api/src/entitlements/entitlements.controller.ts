import { Controller, Get, Param, ParseUUIDPipe, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { EntitlementsService } from './entitlements.service';

@ApiTags('entitlements')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/entitlement')
export class EntitlementsController {
  constructor(private readonly entitlementsService: EntitlementsService) {}

  @Get()
  @ApiOperation({ summary: 'Read server-authoritative household tier and limits' })
  current(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.entitlementsService.current(auth.userId, householdId);
  }
}
