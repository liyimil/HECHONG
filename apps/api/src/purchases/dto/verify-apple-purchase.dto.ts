import { IsString, IsUUID, MaxLength, MinLength } from 'class-validator';

export class VerifyApplePurchaseDto {
  @IsUUID()
  requestId!: string;

  @IsString()
  @MinLength(100)
  @MaxLength(50_000)
  signedTransaction!: string;
}
