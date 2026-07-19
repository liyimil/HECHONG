import { IsIn, IsOptional, IsString, IsUUID, Length, MaxLength } from 'class-validator';

export class AppleOAuthDto {
  @IsString()
  @Length(20, 16_384)
  identityToken!: string;

  @IsString()
  @Length(1, 2_048)
  authorizationCode!: string;

  @IsUUID()
  challengeId!: string;

  @IsString()
  @Length(32, 128)
  nonce!: string;

  @IsString()
  @MaxLength(64)
  consentVersion!: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsOptional()
  @IsUUID()
  deviceId?: string;
}
