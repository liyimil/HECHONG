import { IsUUID } from 'class-validator';

export class UnregisterPushDeviceDto {
  @IsUUID()
  requestId!: string;
}
