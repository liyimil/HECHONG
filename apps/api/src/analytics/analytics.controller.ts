import { Body, Controller, HttpCode, HttpStatus, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { AnalyticsService } from './analytics.service';
import { CreateAnalyticsEventDto } from './dto/create-analytics-event.dto';
import { CreateClientErrorDto } from './dto/create-client-error.dto';

@ApiTags('telemetry')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('telemetry')
export class AnalyticsController {
  constructor(private readonly analytics: AnalyticsService) {}

  @Post('events')
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({ summary: 'Record a whitelisted product event without free text' })
  record(@CurrentAuthContext() auth: CurrentAuth, @Body() body: CreateAnalyticsEventDto) {
    return this.analytics.record(auth.userId, body);
  }

  @Post('client-errors')
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({ summary: 'Record a structured client error without stack or cached data' })
  error(@CurrentAuthContext() auth: CurrentAuth, @Body() body: CreateClientErrorDto) {
    return this.analytics.recordClientError(auth.userId, body);
  }
}
