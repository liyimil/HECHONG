import { DateTime } from 'luxon';

export type ScheduleType = 'DAILY_FIXED' | 'WEEKLY' | 'MONTHLY' | 'ONCE';

export interface ScheduleInput {
  timezone: string;
  localTime: string;
  windowMinutes: number;
  startDate: string;
  endDate?: string;
  scheduleType?: ScheduleType;
  weekdays?: number[];
  dayOfMonth?: number;
  now: Date;
  horizonDays?: number;
}

export interface GeneratedOccurrence {
  scheduledStartAt: Date;
  scheduledEndAt: Date;
  occurrenceIndex: number;
}

export class ScheduleValidationError extends Error {}

export function generateDailyFixedOccurrences(input: ScheduleInput): GeneratedOccurrence[] {
  return generateOccurrences({ ...input, scheduleType: 'DAILY_FIXED' });
}

export function generateOccurrences(input: ScheduleInput): GeneratedOccurrence[] {
  const zoneNow = DateTime.fromJSDate(input.now, { zone: input.timezone });
  if (!zoneNow.isValid) {
    throw new ScheduleValidationError('Invalid IANA timezone');
  }

  const configuredStart = parseLocalDate(input.startDate, input.timezone);
  const configuredEnd = input.endDate ? parseLocalDate(input.endDate, input.timezone) : undefined;
  if (configuredEnd && configuredEnd < configuredStart) {
    throw new ScheduleValidationError('endDate must not be earlier than startDate');
  }

  const horizonDays = input.horizonDays ?? 14;
  if (!Number.isInteger(horizonDays) || horizonDays < 1 || horizonDays > 90) {
    throw new ScheduleValidationError('horizonDays must be between 1 and 90');
  }
  validatePattern(input);

  const today = zoneNow.startOf('day');
  const firstDay = configuredStart > today ? configuredStart : today;
  const horizonEnd = today.plus({ days: horizonDays - 1 });
  const lastDay = configuredEnd && configuredEnd < horizonEnd ? configuredEnd : horizonEnd;
  if (firstDay > lastDay) {
    return [];
  }

  const occurrences: GeneratedOccurrence[] = [];
  for (let day = firstDay; day <= lastDay; day = day.plus({ days: 1 })) {
    if (!matchesPattern(day, input)) {
      continue;
    }
    const localStart = DateTime.fromFormat(
      `${day.toFormat('yyyy-MM-dd')} ${input.localTime}`,
      'yyyy-MM-dd HH:mm',
      { zone: input.timezone, setZone: true },
    );
    if (!localStart.isValid || localStart.toFormat('HH:mm') !== input.localTime) {
      throw new ScheduleValidationError('Configured local time does not exist in this timezone');
    }
    occurrences.push({
      scheduledStartAt: localStart.toUTC().toJSDate(),
      scheduledEndAt: localStart.plus({ minutes: input.windowMinutes }).toUTC().toJSDate(),
      occurrenceIndex: 0,
    });
  }
  return occurrences;
}

function validatePattern(input: ScheduleInput): void {
  const scheduleType = input.scheduleType ?? 'DAILY_FIXED';
  if (scheduleType === 'WEEKLY') {
    if (
      !input.weekdays ||
      input.weekdays.length === 0 ||
      input.weekdays.some((weekday) => !Number.isInteger(weekday) || weekday < 1 || weekday > 7)
    ) {
      throw new ScheduleValidationError('Weekly plans require ISO weekdays from 1 to 7');
    }
  }
  if (
    scheduleType === 'MONTHLY' &&
    (!input.dayOfMonth || !Number.isInteger(input.dayOfMonth) || input.dayOfMonth > 31)
  ) {
    throw new ScheduleValidationError('Monthly plans require dayOfMonth from 1 to 31');
  }
}

function matchesPattern(day: DateTime, input: ScheduleInput): boolean {
  switch (input.scheduleType ?? 'DAILY_FIXED') {
    case 'DAILY_FIXED':
      return true;
    case 'WEEKLY':
      return input.weekdays?.includes(day.weekday) ?? false;
    case 'MONTHLY':
      return day.day === input.dayOfMonth;
    case 'ONCE':
      return day.toFormat('yyyy-MM-dd') === input.startDate;
  }
}

function parseLocalDate(value: string, timezone: string): DateTime {
  const parsed = DateTime.fromISO(value, { zone: timezone, setZone: true }).startOf('day');
  if (!parsed.isValid || parsed.toFormat('yyyy-MM-dd') !== value) {
    throw new ScheduleValidationError('Invalid local calendar date');
  }
  return parsed;
}
