import { IsString, IsUUID, Length } from 'class-validator';

export class BindAppleDto {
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
}
