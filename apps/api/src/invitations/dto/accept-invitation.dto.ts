import { IsOptional, IsString, IsUUID, Length, Matches } from 'class-validator';

export class AcceptInvitationDto {
  @IsUUID()
  requestId!: string;

  @IsOptional()
  @IsString()
  @Length(20, 100)
  token?: string;

  @IsOptional()
  @Matches(/^\d{6}$/)
  code?: string;
}
