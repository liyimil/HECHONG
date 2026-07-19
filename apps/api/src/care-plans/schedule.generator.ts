import { BadRequestException } from '@nestjs/common';
import {
  generateDailyFixedOccurrences as generateDailyFixedOccurrencesDomain,
  generateOccurrences as generateOccurrencesDomain,
  ScheduleValidationError,
  type GeneratedOccurrence,
  type ScheduleInput,
  type ScheduleType,
} from '@hepet/domain';

export type { GeneratedOccurrence, ScheduleInput, ScheduleType };

export function generateDailyFixedOccurrences(input: ScheduleInput): GeneratedOccurrence[] {
  return translateScheduleError(() => generateDailyFixedOccurrencesDomain(input));
}

export function generateOccurrences(input: ScheduleInput): GeneratedOccurrence[] {
  return translateScheduleError(() => generateOccurrencesDomain(input));
}

function translateScheduleError<T>(action: () => T): T {
  try {
    return action();
  } catch (error) {
    if (error instanceof ScheduleValidationError) {
      throw new BadRequestException(error.message);
    }
    throw error;
  }
}
