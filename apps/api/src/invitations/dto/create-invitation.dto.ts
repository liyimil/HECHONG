import { IsIn, IsInt, IsOptional, IsUUID, Max, Min } from 'class-validator';

export class CreateInvitationDto {
  @IsUUID()
  requestId!: string;

  @IsIn(['ADMIN', 'MEMBER', 'READ_ONLY'])
  role!: 'ADMIN' | 'MEMBER' | 'READ_ONLY';

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(168)
  expiresInHours?: number;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(20)
  maxUses?: number;
}
