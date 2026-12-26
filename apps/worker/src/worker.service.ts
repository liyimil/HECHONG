import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { CareTaskStatus, PrismaService, type Prisma } from '@hepet/database';
import { generateOccurrences, type ScheduleType } from '@hepet/domain';

const projectionIntervalMs = 6 * 60 * 60 * 1000;

interface StoredScheduleRule {
  type: ScheduleType;
  startDate: string;
  endDate?: string;
  localTime: string;
  windowMinutes: number;
  weekdays?: number[];
  dayOfMonth?: number;
}

@Injectable()
export class WorkerService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(WorkerService.name);
  private projectionTimer?: NodeJS.Timeout;
  private projectionRunning = false;

  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    await this.projectTasks();
    this.projectionTimer = setInterval(() => void this.projectTasks(), projectionIntervalMs);
    this.projectionTimer.unref();
    this.logger.log('Worker process is ready');
  }

  onModuleDestroy(): void {
    if (this.projectionTimer) {
      clearInterval(this.projectionTimer);
    }
  }

  async projectTasks(now = new Date()): Promise<number> {
    if (this.projectionRunning) {
      return 0;
    }
    this.projectionRunning = true;
    try {
      await this.advanceTaskStatuses(now);
      const horizonEnd = new Date(now.getTime() + 14 * 24 * 60 * 60 * 1000);
      const plans = await this.prisma.carePlan.findMany({
        where: {
          pausedAt: null,
          startsAt: { lt: horizonEnd },
          OR: [{ endsAt: null }, { endsAt: { gte: now } }],
        },
        select: {
          id: true,
          householdId: true,
          petId: true,
          assigneeUserId: true,
          assignmentMode: true,
          assigneeUserIds: true,
          medicationVersionId: true,
          medicationSnapshot: true,
          name: true,
          taskType: true,
          riskLevel: true,
          timezone: true,
          scheduleRule: true,
        },
      });

      let created = 0;
      for (const plan of plans) {
        const rule = this.parseRule(plan.scheduleRule);
        if (!rule) {
          this.logger.error(`Care plan ${plan.id} has an invalid schedule rule`);
          continue;
        }
        const occurrences = generateOccurrences({
          scheduleType: rule.type,
          timezone: plan.timezone,
          localTime: rule.localTime,
          windowMinutes: rule.windowMinutes,
          startDate: rule.startDate,
          ...(rule.endDate ? { endDate: rule.endDate } : {}),
          ...(rule.weekdays ? { weekdays: rule.weekdays } : {}),
          ...(rule.dayOfMonth ? { dayOfMonth: rule.dayOfMonth } : {}),
          now,
        });
        if (occurrences.length === 0) {
          continue;
        }
        const result = await this.prisma.careTask.createMany({
          data: occurrences.map((occurrence) => ({
            householdId: plan.householdId,
            petId: plan.petId,
            planId: plan.id,
            assigneeUserId: plan.assigneeUserId,
            assignmentMode: plan.assignmentMode,
            assigneeUserIds: plan.assigneeUserIds,
            medicationVersionId: plan.medicationVersionId,
            ...(plan.medicationSnapshot !== null
              ? { medicationSnapshot: plan.medicationSnapshot }
              : {}),
            name: plan.name,
            taskType: plan.taskType,
            riskLevel: plan.riskLevel,
            occurrenceIndex: occurrence.occurrenceIndex,
            originalStartAt: occurrence.scheduledStartAt,
            scheduledStartAt: occurrence.scheduledStartAt,
            scheduledEndAt: occurrence.scheduledEndAt,
          })),
          skipDuplicates: true,
        });
        created += result.count;
      }
      return created;
    } finally {
      this.projectionRunning = false;
    }
  }

  private async advanceTaskStatuses(now: Date): Promise<void> {
    // Clock transitions do not change instructions or start a new reminder round.
    await this.prisma.$transaction([
      this.prisma.careTask.updateMany({
        where: {
          status: CareTaskStatus.SCHEDULED,
          scheduledStartAt: { lte: now },
          scheduledEndAt: { gte: now },
        },
        data: { status: CareTaskStatus.ACTIVE },
      }),
      this.prisma.careTask.updateMany({
        where: {
          status: { in: [CareTaskStatus.SCHEDULED, CareTaskStatus.ACTIVE] },
          scheduledEndAt: { lt: now },
        },
        data: { status: CareTaskStatus.OVERDUE },
      }),
    ]);
  }

  private parseRule(value: Prisma.JsonValue): StoredScheduleRule | null {
    if (!value || typeof value !== 'object' || Array.isArray(value)) {
      return null;
    }
    const rule = value as Record<string, Prisma.JsonValue | undefined>;
    if (
      !this.isScheduleType(rule.type) ||
      typeof rule.startDate !== 'string' ||
      typeof rule.localTime !== 'string' ||
      typeof rule.windowMinutes !== 'number'
    ) {
      return null;
    }
    const input: StoredScheduleRule = {
      type: rule.type,
      startDate: rule.startDate,
      localTime: rule.localTime,
      windowMinutes: rule.windowMinutes,
    };
    if (typeof rule.endDate === 'string') input.endDate = rule.endDate;
    if (Array.isArray(rule.weekdays) && rule.weekdays.every((item) => typeof item === 'number')) {
      input.weekdays = rule.weekdays;
    }
    if (typeof rule.dayOfMonth === 'number') input.dayOfMonth = rule.dayOfMonth;
    return input;
  }

  private isScheduleType(value: unknown): value is ScheduleType {
    return ['DAILY_FIXED', 'WEEKLY', 'MONTHLY', 'ONCE'].includes(value as string);
  }
}
