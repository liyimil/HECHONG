import { Body, Controller, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { CareRecordsService } from './care-records.service';
import { CorrectCareRecordDto } from './dto/correct-care-record.dto';
import { RevokeCareRecordDto } from './dto/revoke-care-record.dto';

@ApiTags('care-records')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/care-records')
export class CareRecordsController {
  constructor(private readonly careRecordsService: CareRecordsService) {}

  @Post(':recordId/revoke')
  @ApiOperation({ summary: 'Revoke a record while preserving its audit chain' })
  revoke(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('recordId', ParseUUIDPipe) recordId: string,
    @Body() body: RevokeCareRecordDto,
  ) {
    return this.careRecordsService.revoke(auth.userId, householdId, recordId, body);
  }

  @Post(':recordId/correct')
  @ApiOperation({ summary: 'Supersede a completion record with a corrected fact' })
  correct(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('recordId', ParseUUIDPipe) recordId: string,
    @Body() body: CorrectCareRecordDto,
  ) {
    return this.careRecordsService.correct(auth.userId, householdId, recordId, body);
  }
}
