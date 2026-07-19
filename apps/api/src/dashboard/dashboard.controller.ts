import { Controller, Get, Param, ParseUUIDPipe, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { DashboardService } from './dashboard.service';
import { TimelineQueryDto } from './dto/timeline-query.dto';
import { TodayQueryDto } from './dto/today-query.dto';

@ApiTags('dashboard')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId')
export class DashboardController {
  constructor(private readonly dashboard: DashboardService) {}

  @Get('today')
  @ApiOperation({ summary: 'Load the complete today screen in one household request' })
  today(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Query() query: TodayQueryDto,
  ) {
    return this.dashboard.today(auth.userId, householdId, query);
  }

  @Get('timeline')
  @ApiOperation({ summary: 'Read the most recent 30 days of auditable household activity' })
  timeline(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Query() query: TimelineQueryDto,
  ) {
    return this.dashboard.timeline(auth.userId, householdId, query);
  }
}
