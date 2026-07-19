import { Controller, Get, Param, ParseUUIDPipe, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { ListChangesDto } from './dto/list-changes.dto';
import { SyncService } from './sync.service';

@ApiTags('sync')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/sync')
export class SyncController {
  constructor(private readonly syncService: SyncService) {}

  @Get('changes')
  @ApiOperation({ summary: 'Read ordered household changes after a durable cursor' })
  changes(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Query() query: ListChangesDto,
  ) {
    return this.syncService.changes(auth.userId, householdId, query);
  }

  @Get('snapshot')
  @ApiOperation({ summary: 'Download a bounded household snapshot after cursor expiry' })
  snapshot(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.syncService.snapshot(auth.userId, householdId);
  }
}
