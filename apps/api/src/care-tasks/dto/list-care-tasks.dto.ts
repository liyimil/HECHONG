import { IsDateString, IsOptional } from 'class-validator';

export class ListCareTasksDto {
  @IsOptional()
  @IsDateString()
  from?: string;

  @IsOptional()
  @IsDateString()
  to?: string;
}
