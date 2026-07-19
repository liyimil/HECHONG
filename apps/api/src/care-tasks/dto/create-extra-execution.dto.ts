import { IsBoolean, IsDateString, IsIn, IsInt, IsOptional, IsUUID, Min } from 'class-validator';

export class CreateExtraExecutionDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsBoolean()
  confirmed!: boolean;

  @IsIn(['ACTUALLY_REPEATED', 'VET_INSTRUCTION', 'OFFLINE_CONFLICT_CONFIRMED', 'OTHER'])
  reasonCode!: 'ACTUALLY_REPEATED' | 'VET_INSTRUCTION' | 'OFFLINE_CONFLICT_CONFIRMED' | 'OTHER';

  @IsOptional()
  @IsDateString()
  performedAt?: string;
}
