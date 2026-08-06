import { Type } from 'class-transformer';
import {
  IsEnum,
  IsIn,
  IsISO8601,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  ValidateNested,
} from 'class-validator';
import { AnalyticsEventName, CareTaskType } from '@hepet/database';
import { ApiPropertyOptional } from '@nestjs/swagger';

export class AnalyticsPropertiesDto {
  @IsOptional()
  @IsEnum(CareTaskType)
  taskType?: CareTaskType;

  @IsOptional()
  @IsIn(['APP', 'NOTIFICATION', 'OFFLINE'])
  source?: 'APP' | 'NOTIFICATION' | 'OFFLINE';

  @IsOptional()
  @IsIn(['GRANTED', 'DENIED', 'LIMITED'])
  permissionResult?: 'GRANTED' | 'DENIED' | 'LIMITED';

  @IsOptional()
  @IsIn(['FREE', 'FAMILY'])
  tier?: 'FREE' | 'FAMILY';

  @IsOptional()
  @IsIn(['SUCCESS', 'CANCELED', 'FAILED', 'BLOCKED'])
  outcome?: 'SUCCESS' | 'CANCELED' | 'FAILED' | 'BLOCKED';
}

export class CreateAnalyticsEventDto {
  @IsEnum(AnalyticsEventName)
  eventName!: AnalyticsEventName;

  @IsOptional()
  @IsUUID()
  householdId?: string;

  @IsIn(['ANDROID', 'IOS'])
  platform!: 'ANDROID' | 'IOS';

  @IsString()
  @Matches(/^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$/)
  appVersion!: string;

  @IsISO8601({ strict: true })
  occurredAt!: string;

  @IsOptional()
  @ValidateNested()
  @Type(() => AnalyticsPropertiesDto)
  @ApiPropertyOptional({ type: () => AnalyticsPropertiesDto })
  properties?: AnalyticsPropertiesDto;
}
