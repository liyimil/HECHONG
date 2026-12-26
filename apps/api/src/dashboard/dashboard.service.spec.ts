import { CareRecordType, CareTaskStatus, PrismaService } from '@hepet/database';
import { DashboardService } from './dashboard.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

describe('DashboardService', () => {
  it('distinguishes a missing membership from unrelated HTTP failures', async () => {
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue(null) },
    } as unknown as PrismaService;
    const service = new DashboardService(prisma, {} as EntitlementsService);
    await expect(service.today('removed', 'home', {})).rejects.toMatchObject({
      response: { code: 'HOUSEHOLD_NOT_VISIBLE' },
    });
  });

  it('keeps the latest execution separate from the valid primary completion', async () => {
    const findMany = jest.fn().mockResolvedValue([
      {
        id: 'task',
        version: 2,
        name: '早间任务',
        taskType: 'MEDICATION',
        riskLevel: 'HIGH',
        medicationSnapshot: {
          medicationName: '测试药',
          doseValue: '0.25',
          doseUnit: 'TABLET',
          administrationRoute: 'ORAL',
          privateNote: 'must not be exposed',
        },
        assignmentMode: 'EVERYONE',
        assigneeUserIds: [],
        status: CareTaskStatus.OVERDUE,
        scheduledStartAt: new Date(Date.now() - 3_600_000),
        scheduledEndAt: new Date(Date.now() - 1_800_000),
        pet: { id: 'pet', name: '团子', avatarUrl: null },
        assignee: null,
        records: [
          {
            id: 'extra-record',
            type: CareRecordType.EXTRA_EXECUTION,
            performedAt: new Date('2026-08-06T00:05:00.000Z'),
            actor: { id: 'actor-2', nickname: '爸爸' },
          },
        ],
      },
    ]);
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership' }) },
      pet: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ id: 'pet', name: '团子', avatarUrl: null, species: 'CAT' }]),
      },
      careTask: {
        findMany,
      },
      careRecord: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'primary-record',
            taskId: 'task',
            type: CareRecordType.COMPLETION,
            performedAt: new Date('2026-08-06T00:03:00.000Z'),
            actor: { id: 'actor-1', nickname: '妈妈' },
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
    expect(result.tasks[0]?.medicationSnapshot).toEqual({
      medicationName: '测试药',
      doseValue: '0.25',
      doseUnit: 'TABLET',
      administrationRoute: 'ORAL',
    });
    expect(result.tasks[0]?.latestRecord?.id).toBe('extra-record');
    expect(result.tasks[0]?.primaryRecord?.id).toBe('primary-record');
    expect(findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        include: expect.objectContaining({
          records: expect.objectContaining({
            where: { validity: 'VALID' },
          }),
        }),
      }),
    );
  });
});
