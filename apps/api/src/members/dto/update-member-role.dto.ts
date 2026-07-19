import { IsIn, IsInt, IsUUID, Min } from 'class-validator';

export class UpdateMemberRoleDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsIn(['ADMIN', 'MEMBER', 'READ_ONLY'])
  role!: 'ADMIN' | 'MEMBER' | 'READ_ONLY';
}
