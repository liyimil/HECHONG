import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsTimeZone,
  IsUUID,
  Length,
  Matches,
  Max,
  Min,
} from 'class-validator';

const careTaskTypes = [
  'FEEDING',
  'WATER',
  'WALK',
  'MEDICATION',
  'LITTER',
  'BATH',
  'DEWORMING',
  'VACCINATION',
  'CUSTOM',
] as const;

const taskRiskLevels = ['LOW', 'MEDIUM', 'HIGH'] as const;

export class CreateCarePlanDto {
  @IsUUID()
  petId!: string;

  @IsOptional()
  @IsUUID()
  medicationVersionId?: string;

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

  @IsString()
  @Length(1, 50)
  name!: string;

  @IsIn(careTaskTypes)
  taskType!: (typeof careTaskTypes)[number];

  @IsIn(taskRiskLevels)
  riskLevel!: (typeof taskRiskLevels)[number];

  @IsTimeZone()
  timezone!: string;

  @IsOptional()
  @IsIn(['DAILY_FIXED', 'WEEKLY', 'MONTHLY', 'ONCE'])
  scheduleType?: 'DAILY_FIXED' | 'WEEKLY' | 'MONTHLY' | 'ONCE';

  @Matches(/^([01]\d|2[0-3]):[0-5]\d$/)
  localTime!: string;

  @IsInt()
  @Min(1)
  @Max(720)
  windowMinutes!: number;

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
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(7)
  @ArrayUnique()
  @IsInt({ each: true })
  @Min(1, { each: true })
  @Max(7, { each: true })
  weekdays?: number[];

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(31)
  dayOfMonth?: number;

  @IsDateString({ strict: true })
  startDate!: string;

  @IsOptional()
  @IsDateString({ strict: true })
  endDate?: string;
}
