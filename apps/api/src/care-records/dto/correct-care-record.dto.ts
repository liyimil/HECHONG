import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsDateString, IsIn, IsInt, IsUUID, Min, ValidateIf } from 'class-validator';

export class CorrectCareRecordDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedTaskVersion!: number;

  @IsDateString()
  performedAt!: string;

  @IsIn(['WRONG_TIME', 'WRONG_ACTOR', 'DATA_ENTRY_ERROR', 'OTHER'])
  reasonCode!: 'WRONG_TIME' | 'WRONG_ACTOR' | 'DATA_ENTRY_ERROR' | 'OTHER';

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'Required when reasonCode is WRONG_ACTOR; must identify an active household member',
  })
  @ValidateIf(
    (input: CorrectCareRecordDto) =>
      input.reasonCode === 'WRONG_ACTOR' || input.performedByUserId !== undefined,
  )
  @IsUUID()
  performedByUserId?: string;

  @IsIn(['APP', 'OFFLINE'])
  source!: 'APP' | 'OFFLINE';
}
