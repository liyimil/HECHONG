import { Equals, IsBoolean, IsInt, IsString, IsUUID, Length, Min } from 'class-validator';

export class DeleteHouseholdDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsString()
  @Length(1, 50)
  confirmationName!: string;

  @IsBoolean()
  @Equals(true)
  exportAcknowledged!: true;
}
