import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import {
  CareTaskStatus,
  MembershipRole,
  MembershipStatus,
  NotificationStatus,
  NotificationType,
  PrismaService,
  TaskAssignmentMode,
} from '@hepet/database';

const schedulerIntervalMs = 6 * 60 * 60 * 1000;
const administratorRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

@Injectable()
export class NotificationSchedulerService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(NotificationSchedulerService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    await this.rebuild();
    this.timer = setInterval(() => void this.rebuild(), schedulerIntervalMs);
    this.timer.unref();
    this.logger.log('Notification scheduler is ready');
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async rebuild(now = new Date()): Promise<number> {
    if (this.running) return 0;
    this.running = true;
    try {
      const horizon = new Date(now.getTime() + 24 * 60 * 60 * 1000);
      const recent = new Date(now.getTime() - 24 * 60 * 60 * 1000);
      const tasks = await this.prisma.careTask.findMany({
        where: {
          status: {
            in: [CareTaskStatus.SCHEDULED, CareTaskStatus.ACTIVE, CareTaskStatus.OVERDUE],
          },
          scheduledStartAt: { lt: horizon },
          scheduledEndAt: { gte: recent },
        },
        orderBy: { scheduledStartAt: 'asc' },
        include: { plan: { select: { reminderRule: true } } },
      });
      const householdIds = [...new Set(tasks.map((task) => task.householdId))];
      const memberships = await this.prisma.membership.findMany({
        where: {
          householdId: { in: householdIds },
          status: MembershipStatus.ACTIVE,
          role: { not: MembershipRole.READ_ONLY },
        },
        select: { householdId: true, userId: true, role: true },
      });
      const byHousehold = new Map<string, typeof memberships>();
      for (const membership of memberships) {
        const list = byHousehold.get(membership.householdId) ?? [];
        list.push(membership);
        byHousehold.set(membership.householdId, list);
      }

      const rows: Array<{
        householdId: string;
        petId: string;
        taskId: string;
        recipientUserId: string;
        type: NotificationType;
        status: NotificationStatus;
        scheduledAt: Date;
        dedupeKey: string;
        payload: {
          householdId: string;
          petId: string;
          taskId: string;
          taskType: string;
          riskLevel: string;
          notificationType: NotificationType;
        };
      }> = [];
      for (const task of tasks) {
        const reminders = this.reminderRule(task.plan.reminderRule);
        const active = byHousehold.get(task.householdId) ?? [];
        const activeIds = new Set(active.map((membership) => membership.userId));
        const assigned = task.assigneeUserIds.filter((id) => activeIds.has(id));
        const normalRecipients =
          task.assignmentMode === TaskAssignmentMode.EVERYONE
            ? active.map((membership) => membership.userId)
            : task.assignmentMode === TaskAssignmentMode.PRIMARY_BACKUP
              ? assigned.slice(0, 1)
              : assigned;
        const administratorIds = active
          .filter((membership) => administratorRoles.includes(membership.role))
          .map((membership) => membership.userId);
        const escalationRecipients =
          task.assignmentMode === TaskAssignmentMode.PRIMARY_BACKUP
            ? [...new Set([...assigned.slice(1), ...administratorIds])]
            : administratorIds;
        const schedules = [
          {
            type: NotificationType.UPCOMING,
            at: new Date(task.scheduledStartAt.getTime() - reminders.upcomingMinutes * 60 * 1000),
            recipients: normalRecipients,
          },
          { type: NotificationType.DUE, at: task.scheduledStartAt, recipients: normalRecipients },
          {
            type: NotificationType.OVERDUE,
            at: new Date(task.scheduledEndAt.getTime() + reminders.overdueMinutes * 60 * 1000),
            recipients: normalRecipients,
          },
          {
            type: NotificationType.ESCALATION,
            at: new Date(task.scheduledEndAt.getTime() + reminders.escalationMinutes * 60 * 1000),
            recipients: escalationRecipients,
          },
        ];
        for (const schedule of schedules) {
          if (schedule.at < recent || schedule.at > horizon) continue;
          for (const recipientUserId of new Set(schedule.recipients)) {
            rows.push({
              householdId: task.householdId,
              petId: task.petId,
              taskId: task.id,
              recipientUserId,
              type: schedule.type,
              status: NotificationStatus.SCHEDULED,
              scheduledAt: schedule.at,
              dedupeKey: `${task.id}:${task.version}:${recipientUserId}:${schedule.type}`,
              payload: {
                householdId: task.householdId,
                petId: task.petId,
                taskId: task.id,
                taskType: task.taskType,
                riskLevel: task.riskLevel,
                notificationType: schedule.type,
              },
            });
          }
        }
      }
      if (rows.length === 0) return 0;
      const result = await this.prisma.notification.createMany({
        data: rows,
        skipDuplicates: true,
      });
      return result.count;
    } finally {
      this.running = false;
    }
  }

  private reminderRule(value: unknown): {
    upcomingMinutes: number;
    overdueMinutes: number;
    escalationMinutes: number;
  } {
    const rule = value && typeof value === 'object' && !Array.isArray(value) ? value : {};
    const read = (key: string, fallback: number) => {
      const candidate = (rule as Record<string, unknown>)[key];
      return typeof candidate === 'number' && Number.isInteger(candidate) && candidate >= 0
        ? candidate
        : fallback;
    };
    return {
      upcomingMinutes: read('upcomingMinutes', 5),
      overdueMinutes: read('overdueMinutes', 15),
      escalationMinutes: read('escalationMinutes', 30),
    };
  }
}
