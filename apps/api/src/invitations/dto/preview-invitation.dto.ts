import { IsOptional, IsString, Length, Matches } from 'class-validator';

export class PreviewInvitationDto {
  @IsOptional()
  @IsString()
  @Length(20, 100)
  token?: string;

  @IsOptional()
  @Matches(/^\d{6}$/)
  code?: string;
}
