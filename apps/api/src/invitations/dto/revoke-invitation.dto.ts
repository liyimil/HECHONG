import { IsUUID } from 'class-validator';

export class RevokeInvitationDto {
  @IsUUID()
  requestId!: string;
}
