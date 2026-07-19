import { IsBoolean, IsIn, IsInt, IsOptional, IsUUID, Min } from 'class-validator';

export class SetNotificationPreferenceDto {
  @IsUUID()
  requestId!: string;

  @IsOptional()
  @IsUUID()
  petId?: string;

  @IsOptional()
  @IsIn([
    'FEEDING',
    'WATER',
    'WALK',
    'MEDICATION',
    'LITTER',
    'BATH',
    'DEWORMING',
    'VACCINATION',
    'CUSTOM',
  ])
  taskType?:
    | 'FEEDING'
    | 'WATER'
    | 'WALK'
    | 'MEDICATION'
    | 'LITTER'
    | 'BATH'
    | 'DEWORMING'
    | 'VACCINATION'
    | 'CUSTOM';

  @IsBoolean()
  enabled!: boolean;

  @IsOptional()
  @IsInt()
  @Min(1)
  expectedVersion?: number;
}
