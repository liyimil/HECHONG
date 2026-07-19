import { BadRequestException } from '@nestjs/common';
import { generateDailyFixedOccurrences, generateOccurrences } from './schedule.generator';

describe('generateDailyFixedOccurrences', () => {
  it('generates fourteen local days as UTC instants', () => {
    const occurrences = generateDailyFixedOccurrences({
      timezone: 'Asia/Shanghai',
      localTime: '08:00',
      windowMinutes: 90,
      startDate: '2026-07-18',
      now: new Date('2026-07-18T01:00:00.000Z'),
    });

    expect(occurrences).toHaveLength(14);
    expect(occurrences[0]).toEqual({
      scheduledStartAt: new Date('2026-07-18T00:00:00.000Z'),
      scheduledEndAt: new Date('2026-07-18T01:30:00.000Z'),
      occurrenceIndex: 0,
    });
    expect(occurrences[13]?.scheduledStartAt).toEqual(new Date('2026-07-31T00:00:00.000Z'));
  });

  it('honours future start and inclusive end dates', () => {
    const occurrences = generateDailyFixedOccurrences({
      timezone: 'Asia/Shanghai',
      localTime: '19:30',
      windowMinutes: 30,
      startDate: '2026-07-20',
      endDate: '2026-07-22',
      now: new Date('2026-07-18T01:00:00.000Z'),
    });

    expect(occurrences.map((item) => item.scheduledStartAt.toISOString())).toEqual([
      '2026-07-20T11:30:00.000Z',
      '2026-07-21T11:30:00.000Z',
      '2026-07-22T11:30:00.000Z',
    ]);
  });

  it('returns no occurrences after an ended plan', () => {
    expect(
      generateDailyFixedOccurrences({
        timezone: 'Asia/Shanghai',
        localTime: '08:00',
        windowMinutes: 60,
        startDate: '2026-07-01',
        endDate: '2026-07-10',
        now: new Date('2026-07-18T01:00:00.000Z'),
      }),
    ).toEqual([]);
  });

  it('rejects an invalid date range', () => {
    expect(() =>
      generateDailyFixedOccurrences({
        timezone: 'Asia/Shanghai',
        localTime: '08:00',
        windowMinutes: 60,
        startDate: '2026-07-20',
        endDate: '2026-07-19',
        now: new Date('2026-07-18T01:00:00.000Z'),
      }),
    ).toThrow(BadRequestException);
  });

  it('generates only selected ISO weekdays for weekly plans', () => {
    const occurrences = generateOccurrences({
      scheduleType: 'WEEKLY',
      weekdays: [1, 3],
      timezone: 'Asia/Shanghai',
      localTime: '08:00',
      windowMinutes: 60,
      startDate: '2026-07-18',
      now: new Date('2026-07-18T01:00:00.000Z'),
      horizonDays: 10,
    });

    expect(occurrences.map((item) => item.scheduledStartAt.toISOString())).toEqual([
      '2026-07-20T00:00:00.000Z',
      '2026-07-22T00:00:00.000Z',
      '2026-07-27T00:00:00.000Z',
    ]);
  });

  it('skips absent month days and handles leap day', () => {
    const occurrences = generateOccurrences({
      scheduleType: 'MONTHLY',
      dayOfMonth: 29,
      timezone: 'Asia/Shanghai',
      localTime: '08:00',
      windowMinutes: 60,
      startDate: '2028-01-01',
      now: new Date('2028-01-01T00:00:00.000Z'),
      horizonDays: 90,
    });

    expect(occurrences.map((item) => item.scheduledStartAt.toISOString())).toEqual([
      '2028-01-29T00:00:00.000Z',
      '2028-02-29T00:00:00.000Z',
      '2028-03-29T00:00:00.000Z',
    ]);
  });

  it('generates one task for a one-time plan', () => {
    const occurrences = generateOccurrences({
      scheduleType: 'ONCE',
      timezone: 'Asia/Shanghai',
      localTime: '16:00',
      windowMinutes: 60,
      startDate: '2026-07-25',
      now: new Date('2026-07-18T00:00:00.000Z'),
    });

    expect(occurrences).toHaveLength(1);
    expect(occurrences[0]?.scheduledStartAt.toISOString()).toBe('2026-07-25T08:00:00.000Z');
  });
});
