import { IsString, Length } from 'class-validator';

export class RequestSmsCodeDto {
  @IsString()
  @Length(5, 32)
  phone!: string;

  @IsString()
  @Length(1, 64)
  consentVersion!: string;
}
