import { Equals, IsString, IsUUID } from 'class-validator';

export class RequestAccountDeletionDto {
  @IsUUID()
  requestId!: string;

  @IsString()
  @Equals('注销账号')
  confirmationText!: '注销账号';
}
