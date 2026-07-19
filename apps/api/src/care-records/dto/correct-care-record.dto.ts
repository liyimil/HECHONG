import { IsDateString, IsIn, IsInt, IsUUID, Min } from 'class-validator';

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

  @IsIn(['APP', 'OFFLINE'])
  source!: 'APP' | 'OFFLINE';
}
