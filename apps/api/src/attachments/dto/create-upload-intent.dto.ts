import { IsIn, IsInt, IsOptional, IsString, IsUUID, Matches, Max, Min } from 'class-validator';

export class CreateUploadIntentDto {
  @IsUUID()
  requestId!: string;

  @IsOptional()
  @IsUUID()
  petId?: string;

  @IsOptional()
  @IsUUID()
  careRecordId?: string;

  @IsString()
  @IsIn(['image/jpeg', 'image/png', 'application/pdf'])
  mediaType!: 'image/jpeg' | 'image/png' | 'application/pdf';

  @IsInt()
  @Min(1)
  @Max(10 * 1024 * 1024)
  sizeBytes!: number;

  @Matches(/^[a-f0-9]{64}$/)
  sha256!: string;
}
