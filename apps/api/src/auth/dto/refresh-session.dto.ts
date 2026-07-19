import { IsString, IsUUID, Length } from 'class-validator';

export class RefreshSessionDto {
  @IsUUID()
  deviceId!: string;

  @IsString()
  @Length(32, 256)
  refreshToken!: string;
}
