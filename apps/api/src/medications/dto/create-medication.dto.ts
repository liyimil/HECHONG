import { IsDateString, IsIn, IsOptional, IsString, IsUUID, Length, Matches } from 'class-validator';

export class CreateMedicationDto {
  @IsUUID()
  requestId!: string;

  @IsUUID()
  petId!: string;

  @IsString()
  @Length(1, 80)
  name!: string;

  @Matches(/^\d{1,8}(\.\d{1,4})?$/)
  doseValue!: string;

  @IsIn(['MG', 'ML', 'TABLET', 'CAPSULE', 'DROP', 'CUSTOM'])
  doseUnit!: 'MG' | 'ML' | 'TABLET' | 'CAPSULE' | 'DROP' | 'CUSTOM';

  @IsIn(['ORAL', 'TOPICAL', 'INJECTION', 'OTHER'])
  administrationRoute!: 'ORAL' | 'TOPICAL' | 'INJECTION' | 'OTHER';

  @IsOptional()
  @IsDateString()
  effectiveFrom?: string;
}
