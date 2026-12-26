import {
  CareTaskStatus,
  CareTaskType,
  MembershipRole,
  PrismaService,
  TaskAssignmentMode,
  TaskRiskLevel,
} from '@hepet/database';
import { NotificationSchedulerService } from './notification-scheduler.service';

describe('NotificationSchedulerService', () => {
  it.each([
    ['08:02', 5, ['OVERDUE', 'ESCALATION']],
    ['09:15', 5, ['ESCALATION']],
    ['09:31', 5, []],
    ['07:30', 0, ['DUE', 'OVERDUE', 'ESCALATION']],
  ] as const)('rebuilds only unsent stages after undo at %s', async (time, lead, expected) => {
    const createdAt = new Date(`2026-07-18T${time}:00Z`);
    const findMany = jest.fn().mockResolvedValue([
      {
        id: 'task',
        householdId: 'home',
        petId: 'pet',
        version: 5,
        assignmentMode: TaskAssignmentMode.EVERYONE,
        assigneeUserIds: [],
        scheduledStartAt: new Date('2026-07-18T08:00:00Z'),
        scheduledEndAt: new Date('2026-07-18T09:00:00Z'),
        records: [{ createdAt }],
        plan: { reminderRule: { upcomingMinutes: lead } },
      },
    ]);
    const stages: string[] = [];
    const scheduler = new NotificationSchedulerService({
      careTask: { findMany },
      membership: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ householdId: 'home', userId: 'user', role: MembershipRole.ADMIN }]),
      },
      notification: {
        createMany: ({ data }: { data: Array<{ type: string; scheduledAt: Date }> }) => {
          for (const row of data) {
            expect(row.scheduledAt.getTime()).toBeGreaterThan(createdAt.getTime());
            stages.push(row.type);
          }
          return { count: data.length };
        },
      },
    } as unknown as PrismaService);
    await scheduler.rebuild(new Date('2026-07-18T09:32:00Z'));
    expect(stages).toEqual(expected);
    expect(findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        include: expect.objectContaining({
          records: expect.objectContaining({
            where: { type: 'REVOCATION' },
            orderBy: { createdAt: 'desc' },
            take: 1,
          }),
        }),
      }),
    );
  });

  it('picks up a move on the next poll and excludes elapsed reminders', async () => {
    const findMany = jest
      .fn()
      .mockResolvedValueOnce([])
      .mockResolvedValueOnce([
        {
          id: 'task',
          householdId: 'home',
          petId: 'pet',
          version: 4,
          assignmentMode: TaskAssignmentMode.EVERYONE,
          assigneeUserIds: [],
          scheduledStartAt: new Date('2026-07-18T08:00:00Z'),
          scheduledEndAt: new Date('2026-07-18T09:00:00Z'),
          manuallyEditedAt: new Date('2026-07-18T07:59:05Z'),
          records: [],
          plan: { reminderRule: {} },
        },
      ]);
    const createMany = jest.fn().mockResolvedValue({ count: 2 });
    const scheduler = new NotificationSchedulerService({
      careTask: { findMany },
      membership: {
        findMany: jest
          .fn()
          .mockResolvedValue([
            { householdId: 'home', userId: 'user', role: MembershipRole.MEMBER },
          ]),
      },
      notification: { createMany },
    } as unknown as PrismaService);
    await scheduler.rebuild(new Date('2026-07-18T07:59:00Z'));
    await scheduler.rebuild(new Date('2026-07-18T07:59:20Z'), true);
    expect(findMany).toHaveBeenLastCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ updatedAt: { gte: new Date('2026-07-18T07:58:40Z') } }),
      }),
    );
    expect(createMany).toHaveBeenCalledWith({
      skipDuplicates: true,
      data: [
        expect.objectContaining({
          type: 'DUE',
          payload: expect.objectContaining({ taskVersion: 4 }),
        }),
        expect.objectContaining({
          type: 'OVERDUE',
          payload: expect.objectContaining({ taskVersion: 4 }),
        }),
      ],
    });
  });

  it('routes normal reminders to the primary and escalation to backup plus administrators', async () => {
    const primary = '11111111-1111-4111-8111-111111111111';
    const backup = '22222222-2222-4222-8222-222222222222';
    const creator = '33333333-3333-4333-8333-333333333333';
    const householdId = '44444444-4444-4444-8444-444444444444';
    const taskId = '55555555-5555-4555-8555-555555555555';
    const createMany = jest.fn().mockImplementation((argument: { data: unknown[] }) => ({
      count: argument.data.length,
    }));
    const prisma = {
      careTask: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: taskId,
            householdId,
            petId: '66666666-6666-4666-8666-666666666666',
            planId: '77777777-7777-4777-8777-777777777777',
            assigneeUserId: primary,
            assignmentMode: TaskAssignmentMode.PRIMARY_BACKUP,
            assigneeUserIds: [primary, backup],
            name: 'Medication',
            taskType: CareTaskType.MEDICATION,
            occurrenceIndex: 0,
            scheduledStartAt: new Date('2026-07-18T08:00:00.000Z'),
            scheduledEndAt: new Date('2026-07-18T09:00:00.000Z'),
            status: CareTaskStatus.SCHEDULED,
            riskLevel: TaskRiskLevel.HIGH,
            version: 3,
            completedAt: null,
            manuallyEditedAt: null,
            records: [],
            createdAt: new Date(),
            updatedAt: new Date(),
            plan: {
              reminderRule: {
                upcomingMinutes: 10,
                overdueMinutes: 20,
                escalationMinutes: 45,
              },
            },
          },
        ]),
      },
      membership: {
        findMany: jest.fn().mockResolvedValue([
          { householdId, userId: primary, role: MembershipRole.MEMBER },
          { householdId, userId: backup, role: MembershipRole.MEMBER },
          { householdId, userId: creator, role: MembershipRole.CREATOR },
        ]),
      },
      notification: { createMany },
    } as unknown as PrismaService;

    await expect(
      new NotificationSchedulerService(prisma).rebuild(new Date('2026-07-18T07:00:00.000Z')),
    ).resolves.toBe(5);
    const rows = (createMany.mock.calls[0]?.[0] as { data: Array<Record<string, unknown>> }).data;
    const normal = rows.filter((row) => row.type !== 'ESCALATION');
    const escalation = rows.filter((row) => row.type === 'ESCALATION');

    expect(new Set(normal.map((row) => row.recipientUserId))).toEqual(new Set([primary]));
    expect(new Set(escalation.map((row) => row.recipientUserId))).toEqual(
      new Set([backup, creator]),
    );
    expect(rows.every((row) => String(row.dedupeKey).includes(`${taskId}:3:`))).toBe(true);
    expect(rows.find((row) => row.type === 'UPCOMING')?.scheduledAt).toEqual(
      new Date('2026-07-18T07:50:00.000Z'),
    );
    expect(rows.find((row) => row.type === 'OVERDUE')?.scheduledAt).toEqual(
      new Date('2026-07-18T09:20:00.000Z'),
    );
    expect(rows.find((row) => row.type === 'ESCALATION')?.scheduledAt).toEqual(
      new Date('2026-07-18T09:45:00.000Z'),
    );
  });
});
