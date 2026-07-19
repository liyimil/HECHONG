import { IsIn, IsISO8601, IsString, Matches, MaxLength } from 'class-validator';

export class CreateClientErrorDto {
  @IsString()
  @Matches(/^[A-Z][A-Z0-9_]{2,63}$/)
  errorCode!: string;

  @IsString()
  @Matches(/^[A-Z][A-Z0-9_]{2,63}$/)
  screen!: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsString()
  @MaxLength(40)
  @Matches(/^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$/)
  appVersion!: string;

  @IsISO8601({ strict: true })
  occurredAt!: string;
}
