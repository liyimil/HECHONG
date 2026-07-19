import { IsIn, IsInt, IsUUID, Min } from 'class-validator';

export class SkipCareTaskDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsIn(['NOT_NEEDED', 'PET_UNAVAILABLE', 'VET_INSTRUCTION', 'OTHER'])
  reasonCode!: 'NOT_NEEDED' | 'PET_UNAVAILABLE' | 'VET_INSTRUCTION' | 'OTHER';

  @IsIn(['APP', 'NOTIFICATION', 'OFFLINE'])
  source!: 'APP' | 'NOTIFICATION' | 'OFFLINE';
}
