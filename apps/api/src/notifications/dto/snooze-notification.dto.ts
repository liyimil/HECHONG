import { IsInt, IsUUID, Max, Min } from 'class-validator';

export class SnoozeNotificationDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(5)
  @Max(120)
  minutes!: number;
}
