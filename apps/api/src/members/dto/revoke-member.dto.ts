import { IsInt, IsUUID, Min } from 'class-validator';

export class RevokeMemberDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;
}
