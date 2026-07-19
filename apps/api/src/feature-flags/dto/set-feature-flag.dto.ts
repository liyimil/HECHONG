import { IsBoolean, IsIn, IsOptional, IsUUID } from 'class-validator';

export class SetFeatureFlagDto {
  @IsUUID()
  requestId!: string;

  @IsBoolean()
  enabled!: boolean;

  @IsIn(['GLOBAL', 'HOUSEHOLD', 'USER'])
  scope!: 'GLOBAL' | 'HOUSEHOLD' | 'USER';

  @IsOptional()
  @IsUUID()
  scopeId?: string;
}
