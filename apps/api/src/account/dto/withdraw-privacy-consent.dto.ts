import { IsUUID } from 'class-validator';

export class WithdrawPrivacyConsentDto {
  @IsUUID()
  requestId!: string;
}
