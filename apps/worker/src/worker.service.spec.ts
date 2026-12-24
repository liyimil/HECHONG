import { CareTaskStatus, CareTaskType, PrismaService, TaskRiskLevel } from '@hepet/database';
import { WorkerService } from './worker.service';

describe('WorkerService task projection', () => {
  it('rolls statuses and inserts missing occurrences with database deduplication enabled', async () => {
    const updateMany = jest.fn().mockReturnValue({});
    const createMany = jest.fn().mockResolvedValue({ count: 14 });
    const prisma = {
      $transaction: jest.fn().mockResolvedValue([]),
      carePlan: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: '11111111-1111-4111-8111-111111111111',
            householdId: '22222222-2222-4222-8222-222222222222',
            petId: '33333333-3333-4333-8333-333333333333',
            assigneeUserId: null,
            assignmentMode: 'EVERYONE',
            assigneeUserIds: [],
            medicationVersionId: null,
            medicationSnapshot: null,
            name: 'Breakfast',
            taskType: CareTaskType.FEEDING,
            riskLevel: TaskRiskLevel.MEDIUM,
            timezone: 'Asia/Shanghai',
            scheduleRule: {
              type: 'DAILY_FIXED',
              startDate: '2026-07-18',
              localTime: '08:00',
              windowMinutes: 60,
            },
          },
        ]),
      },
      careTask: {
        updateMany,
        createMany,
      },
    } as unknown as PrismaService;
    const worker = new WorkerService(prisma);

    await expect(worker.projectTasks(new Date('2026-07-18T01:00:00.000Z'))).resolves.toBe(14);
    expect(createMany).toHaveBeenCalledWith(expect.objectContaining({ skipDuplicates: true }));
    for (const status of [CareTaskStatus.ACTIVE, CareTaskStatus.OVERDUE]) {
      expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({ data: { status } }));
    }
  });
});
