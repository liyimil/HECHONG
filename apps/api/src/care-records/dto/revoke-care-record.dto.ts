import { IsIn, IsInt, IsUUID, Min } from 'class-validator';

export class RevokeCareRecordDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedTaskVersion!: number;

  @IsIn(['WRONG_TASK', 'WRONG_TIME', 'NOT_PERFORMED', 'DUPLICATE_ENTRY', 'OTHER'])
  reasonCode!: 'WRONG_TASK' | 'WRONG_TIME' | 'NOT_PERFORMED' | 'DUPLICATE_ENTRY' | 'OTHER';
}
