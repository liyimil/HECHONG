import { IsIn, IsOptional, IsString, IsUUID, Length, Matches } from 'class-validator';

export class VerifySmsCodeDto {
  @IsUUID()
  challengeId!: string;

  @IsString()
  @Length(5, 32)
  phone!: string;

  @IsString()
  @Matches(/^\d{6}$/)
  code!: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsOptional()
  @IsUUID()
  deviceId?: string;
}
