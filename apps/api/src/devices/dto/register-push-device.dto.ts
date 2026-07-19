import { IsIn, IsString, IsUUID, Length } from 'class-validator';

export class RegisterPushDeviceDto {
  @IsUUID()
  requestId!: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsIn(['JPUSH'])
  provider!: 'JPUSH';

  @IsString()
  @Length(10, 512)
  registrationId!: string;
}
