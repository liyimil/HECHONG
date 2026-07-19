import { IsIn, IsOptional, IsString, IsUUID, Length, MaxLength } from 'class-validator';

export class WechatOAuthDto {
  @IsString()
  @Length(1, 512)
  code!: string;

  @IsString()
  @MaxLength(64)
  consentVersion!: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsOptional()
  @IsUUID()
  deviceId?: string;
}
