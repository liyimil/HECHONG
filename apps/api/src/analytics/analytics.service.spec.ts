import { AnalyticsEventName, PrismaService } from '@hepet/database';
import { AnalyticsService } from './analytics.service';

describe('AnalyticsService', () => {
  it('persists only the structured product-event fields supplied by the DTO boundary', async () => {
    const create = jest.fn().mockResolvedValue({
      id: '11111111-1111-4111-8111-111111111111',
      receivedAt: new Date(),
    });
    const prisma = { analyticsEvent: { create } } as unknown as PrismaService;

    await new AnalyticsService(prisma).record('22222222-2222-4222-8222-222222222222', {
      eventName: AnalyticsEventName.CARE_TASK_COMPLETED,
      platform: 'ANDROID',
      appVersion: '1.0.0',
      occurredAt: '2026-07-18T08:00:00.000Z',
      properties: { source: 'APP', outcome: 'SUCCESS' },
    });

    expect(create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.not.objectContaining({
          note: expect.anything(),
          medicationName: expect.anything(),
        }),
      }),
    );
  });
});
