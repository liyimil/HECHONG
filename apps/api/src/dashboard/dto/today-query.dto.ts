import { IsDateString, IsOptional, IsString, IsUUID, Matches } from 'class-validator';

export class TodayQueryDto {
  @IsOptional()
  @IsDateString()
  date?: string;

  @IsOptional()
  @IsString()
  @Matches(/^[A-Za-z_]+(?:\/[A-Za-z0-9_+-]+)+$/)
  timezone?: string;

  @IsOptional()
  @IsUUID()
  petId?: string;
}
