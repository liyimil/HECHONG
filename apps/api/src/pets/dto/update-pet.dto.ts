import { IsDateString, IsIn, IsInt, IsOptional, IsString, Length, Max, Min } from 'class-validator';

export class UpdatePetDto {
  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsOptional()
  @IsString()
  @Length(1, 30)
  name?: string;

  @IsOptional()
  @IsIn(['CAT', 'DOG'])
  species?: 'CAT' | 'DOG';

  @IsOptional()
  @IsDateString({ strict: true })
  birthDate?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(200_000)
  weightGrams?: number;
}
