import { IsDateString, IsIn, IsInt, IsOptional, IsUUID, Min } from 'class-validator';

export class CompleteCareTaskDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsOptional()
  @IsDateString()
  performedAt?: string;

  @IsIn(['APP', 'NOTIFICATION', 'OFFLINE'])
  source!: 'APP' | 'NOTIFICATION' | 'OFFLINE';
}
