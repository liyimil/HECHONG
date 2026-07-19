import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  IsBoolean,
  IsDateString,
  IsInt,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  Max,
  Min,
} from 'class-validator';

export class UpdateCarePlanDto {
  @IsInt()
  @Min(1)
  expectedVersion!: number;

  @IsOptional()
  @IsUUID()
  medicationVersionId?: string;

  @IsOptional()
  @IsString()
  @Length(1, 50)
  name?: string;

  @IsOptional()
  @IsUUID()
  assigneeUserId?: string;

  @IsOptional()
  @IsIn(['EVERYONE', 'SINGLE', 'ANY_OF', 'PRIMARY_BACKUP'])
  assignmentMode?: 'EVERYONE' | 'SINGLE' | 'ANY_OF' | 'PRIMARY_BACKUP';

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(10)
  @ArrayUnique()
  @IsUUID('4', { each: true })
  assigneeUserIds?: string[];

  @IsOptional()
  @Matches(/^([01]\d|2[0-3]):[0-5]\d$/)
  localTime?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(720)
  windowMinutes?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(720)
  upcomingReminderMinutes?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(1440)
  overdueReminderMinutes?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(1440)
  escalationReminderMinutes?: number;

  @IsOptional()
  @IsDateString({ strict: true })
  endDate?: string;

  @IsOptional()
  @IsBoolean()
  paused?: boolean;
}
