import { CareTaskStatus, PrismaService } from '@hepet/database';
import { DashboardService } from './dashboard.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

describe('DashboardService', () => {
  it('returns progress, urgent tasks and latest executor in one today response', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      pet: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ id: 'pet', name: '团子', avatarUrl: null, species: 'CAT' }]),
      },
      careTask: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'task',
            version: 2,
            name: '早餐',
            taskType: 'FEEDING',
            riskLevel: 'MEDIUM',
            assignmentMode: 'EVERYONE',
            assigneeUserIds: [],
            status: CareTaskStatus.OVERDUE,
            scheduledStartAt: new Date(Date.now() - 3_600_000),
            scheduledEndAt: new Date(Date.now() - 1_800_000),
            pet: { id: 'pet', name: '团子', avatarUrl: null },
            assignee: null,
            records: [],
          },
        ]),
      },
      auditLog: { findFirst: jest.fn().mockResolvedValue(null) },
    } as unknown as PrismaService;

    const entitlements = {
      historyBoundary: jest.fn().mockResolvedValue(new Date()),
    } as unknown as EntitlementsService;
    const result = await new DashboardService(prisma, entitlements).today(
      '11111111-1111-4111-8111-111111111111',
      '22222222-2222-4222-8222-222222222222',
      { timezone: 'Asia/Shanghai' },
    );

    expect(result.progress).toEqual({ completed: 0, total: 1, ratio: 0 });
    expect(result.urgentTasks).toHaveLength(1);
    expect(result.tasks[0]?.displayStatus).toBe('OVERDUE');
  });
});
