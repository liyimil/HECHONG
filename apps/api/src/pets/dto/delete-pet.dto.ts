import { IsInt, IsString, IsUUID, Length, Min } from 'class-validator';

export class DeletePetDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsString()
  @Length(1, 30)
  confirmationName!: string;
}
