import { IsInt, IsUUID, Max, Min } from 'class-validator';

export class GrantTestEntitlementDto {
  @IsUUID()
  requestId!: string;

  @IsInt()
  @Min(1)
  @Max(365)
  durationDays!: number;
}
