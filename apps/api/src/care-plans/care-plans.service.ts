import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import {
  CareTaskStatus,
  CareTaskType,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
  TaskAssignmentMode,
  TaskRiskLevel,
} from '@hepet/database';
import type { CreateCarePlanDto } from './dto/create-care-plan.dto';
import type { UpdateCarePlanDto } from './dto/update-care-plan.dto';
import { EntitlementsService } from '../entitlements/entitlements.service';
import {
  generateDailyFixedOccurrences,
  generateOccurrences,
  type ScheduleInput,
  type ScheduleType,
} from './schedule.generator';

const planManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

@Injectable()
export class CarePlansService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly entitlements: EntitlementsService,
  ) {}

  async create(userId: string, householdId: string, input: CreateCarePlanDto) {
    const scheduleType = input.scheduleType ?? 'DAILY_FIXED';
    const occurrences = generateOccurrences({ ...input, scheduleType, now: new Date() });
    const assignment = this.normalizeAssignment(
      input.assignmentMode,
      input.assigneeUserIds ?? (input.assigneeUserId ? [input.assigneeUserId] : []),
    );

    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, planManagerRoles);
      const pet = await transaction.pet.findFirst({
        where: { id: input.petId, householdId, deletedAt: null },
        select: { id: true },
      });
      if (!pet) {
        throw new NotFoundException('Pet does not exist in this household');
      }
      await this.entitlements.assertCanAddPlan(transaction, householdId, pet.id);
      await this.requireAssignees(transaction, householdId, assignment.assigneeUserIds);

      const taskType = CareTaskType[input.taskType];
      const riskLevel = TaskRiskLevel[input.riskLevel];
      const medication = await this.resolveMedicationVersion(
        transaction,
        householdId,
        pet.id,
        taskType,
        input.medicationVersionId,
      );
      const plan = await transaction.carePlan.create({
        data: {
          householdId,
          petId: pet.id,
          assigneeUserId: assignment.assigneeUserId,
          assignmentMode: assignment.assignmentMode,
          assigneeUserIds: assignment.assigneeUserIds,
          ...(medication
            ? {
                medicationVersionId: medication.id,
                medicationSnapshot: medication.snapshot,
              }
            : {}),
          name: input.name.trim(),
          taskType,
          riskLevel,
          timezone: input.timezone,
          scheduleRule: {
            type: scheduleType,
            startDate: input.startDate,
            ...(input.endDate ? { endDate: input.endDate } : {}),
            localTime: input.localTime,
            windowMinutes: input.windowMinutes,
            ...(input.weekdays ? { weekdays: input.weekdays } : {}),
            ...(input.dayOfMonth ? { dayOfMonth: input.dayOfMonth } : {}),
          },
          reminderRule: {
            upcomingMinutes: input.upcomingReminderMinutes ?? 5,
            overdueMinutes: input.overdueReminderMinutes ?? 15,
            escalationMinutes: input.escalationReminderMinutes ?? 30,
          },
          startsAt: this.localBoundary(input.startDate, input.localTime, input.timezone),
          ...(input.endDate
            ? { endsAt: this.localBoundary(input.endDate, '23:59', input.timezone) }
            : {}),
        },
      });

      if (occurrences.length > 0) {
        await transaction.careTask.createMany({
          data: occurrences.map((occurrence) => ({
            householdId,
            petId: pet.id,
            planId: plan.id,
            assigneeUserId: plan.assigneeUserId,
            assignmentMode: plan.assignmentMode,
            assigneeUserIds: plan.assigneeUserIds,
            medicationVersionId: plan.medicationVersionId,
            ...(plan.medicationSnapshot ? { medicationSnapshot: plan.medicationSnapshot } : {}),
            name: plan.name,
            taskType,
            riskLevel,
            occurrenceIndex: occurrence.occurrenceIndex,
            originalStartAt: occurrence.scheduledStartAt,
            scheduledStartAt: occurrence.scheduledStartAt,
            scheduledEndAt: occurrence.scheduledEndAt,
          })),
          skipDuplicates: true,
        });
      }

      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'CARE_PLAN',
          resourceId: plan.id,
          resourceVer: plan.version,
          changeType: 'CREATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'CARE_PLAN_CREATED',
          resourceType: 'CARE_PLAN',
          resourceId: plan.id,
          afterData: {
            petId: plan.petId,
            name: plan.name,
            taskType: plan.taskType,
            riskLevel: plan.riskLevel,
            assignmentMode: plan.assignmentMode,
            assigneeUserIds: plan.assigneeUserIds,
            reminderRule: plan.reminderRule,
            timezone: plan.timezone,
            startsAt: plan.startsAt.toISOString(),
            endsAt: plan.endsAt?.toISOString() ?? null,
            version: plan.version,
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'CARE_PLAN',
          aggregateId: plan.id,
          eventType: 'CARE_PLAN_CREATED',
          payload: { householdId, planId: plan.id, changeSequence: sequence.toString() },
        },
      });
      return { ...plan, generatedTaskCount: occurrences.length };
    });
  }

  async list(userId: string, householdId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    return this.prisma.carePlan.findMany({
      where: { householdId },
      orderBy: { createdAt: 'asc' },
    });
  }

  async update(userId: string, householdId: string, planId: string, input: UpdateCarePlanDto) {
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, planManagerRoles);
      const before = await transaction.carePlan.findFirst({ where: { id: planId, householdId } });
      if (!before) {
        throw new NotFoundException('Care plan does not exist');
      }
      const assignment = this.normalizeAssignment(
        input.assignmentMode ?? before.assignmentMode,
        input.assigneeUserIds ??
          (input.assigneeUserId ? [input.assigneeUserId] : before.assigneeUserIds),
      );
      await this.requireAssignees(transaction, householdId, assignment.assigneeUserIds);
      const medication = await this.resolveMedicationVersion(
        transaction,
        householdId,
        before.petId,
        before.taskType,
        input.medicationVersionId ?? before.medicationVersionId ?? undefined,
      );

      const priorRule = this.parseScheduleRule(before.scheduleRule);
      const priorReminders = this.parseReminderRule(before.reminderRule);
      const rule: ScheduleInput = {
        timezone: before.timezone,
        scheduleType: priorRule.scheduleType ?? 'DAILY_FIXED',
        startDate: priorRule.startDate,
        localTime: input.localTime ?? priorRule.localTime,
        windowMinutes: input.windowMinutes ?? priorRule.windowMinutes,
        ...((input.endDate ?? priorRule.endDate)
          ? { endDate: input.endDate ?? priorRule.endDate }
          : {}),
        ...(priorRule.weekdays ? { weekdays: priorRule.weekdays } : {}),
        ...(priorRule.dayOfMonth ? { dayOfMonth: priorRule.dayOfMonth } : {}),
        now: new Date(),
      };
      generateOccurrences(rule);

      const updatedCount = await transaction.carePlan.updateMany({
        where: { id: planId, householdId, version: input.expectedVersion },
        data: {
          ...(input.name !== undefined ? { name: input.name.trim() } : {}),
          assigneeUserId: assignment.assigneeUserId,
          assignmentMode: assignment.assignmentMode,
          assigneeUserIds: assignment.assigneeUserIds,
          medicationVersionId: medication?.id ?? null,
          medicationSnapshot: medication?.snapshot ?? Prisma.JsonNull,
          ...(input.paused !== undefined ? { pausedAt: input.paused ? new Date() : null } : {}),
          ...(input.endDate !== undefined
            ? { endsAt: this.localBoundary(input.endDate, '23:59', before.timezone) }
            : {}),
          scheduleRule: {
            type: rule.scheduleType ?? 'DAILY_FIXED',
            startDate: rule.startDate,
            ...(rule.endDate ? { endDate: rule.endDate } : {}),
            localTime: rule.localTime,
            windowMinutes: rule.windowMinutes,
            ...(rule.weekdays ? { weekdays: rule.weekdays } : {}),
            ...(rule.dayOfMonth ? { dayOfMonth: rule.dayOfMonth } : {}),
          },
          reminderRule: {
            upcomingMinutes: input.upcomingReminderMinutes ?? priorReminders.upcomingMinutes,
            overdueMinutes: input.overdueReminderMinutes ?? priorReminders.overdueMinutes,
            escalationMinutes: input.escalationReminderMinutes ?? priorReminders.escalationMinutes,
          },
          version: { increment: 1 },
        },
      });
      if (updatedCount.count !== 1) {
        throw new ForbiddenException('Care plan version changed; refresh before retrying');
      }
      const plan = await transaction.carePlan.findUniqueOrThrow({ where: { id: planId } });

      const effectiveAt = new Date();
      await transaction.careTask.deleteMany({
        where: {
          planId,
          scheduledStartAt: { gt: effectiveAt },
          status: CareTaskStatus.SCHEDULED,
          manuallyEditedAt: null,
          records: { none: {} },
        },
      });
      let generatedTaskCount = 0;
      if (!plan.pausedAt) {
        const occurrences = generateOccurrences({ ...rule, now: effectiveAt }).filter(
          (occurrence) => occurrence.scheduledStartAt > effectiveAt,
        );
        const created = await transaction.careTask.createMany({
          data: occurrences.map((occurrence) => ({
            householdId,
            petId: plan.petId,
            planId,
            assigneeUserId: plan.assigneeUserId,
            assignmentMode: plan.assignmentMode,
            assigneeUserIds: plan.assigneeUserIds,
            medicationVersionId: plan.medicationVersionId,
            ...(plan.medicationSnapshot ? { medicationSnapshot: plan.medicationSnapshot } : {}),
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
        generatedTaskCount = created.count;
      }

      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'CARE_PLAN',
          resourceId: plan.id,
          resourceVer: plan.version,
          changeType: 'UPDATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'CARE_PLAN_UPDATED',
          resourceType: 'CARE_PLAN',
          resourceId: plan.id,
          beforeData: this.planAuditData(before),
          afterData: this.planAuditData(plan),
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'CARE_PLAN',
          aggregateId: plan.id,
          eventType: plan.pausedAt ? 'CARE_PLAN_PAUSED' : 'CARE_PLAN_UPDATED',
          payload: { householdId, planId: plan.id, changeSequence: sequence.toString() },
        },
      });
      return { ...plan, generatedTaskCount };
    });
  }

  private localBoundary(date: string, time: string, timezone: string): Date {
    const occurrence = generateDailyFixedOccurrences({
      timezone,
      localTime: time,
      windowMinutes: 1,
      startDate: date,
      endDate: date,
      now: new Date(`${date}T00:00:00.000Z`),
      horizonDays: 2,
    })[0];
    if (!occurrence) {
      throw new NotFoundException('Unable to resolve plan date');
    }
    return occurrence.scheduledStartAt;
  }

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
    allowedRoles?: MembershipRole[],
  ): Promise<void> {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) {
      throw new NotFoundException('Household does not exist or is not visible');
    }
    if (allowedRoles && !allowedRoles.includes(membership.role)) {
      throw new ForbiddenException('Current role cannot manage care plans');
    }
  }

  private async requireAssignees(
    database: Prisma.TransactionClient,
    householdId: string,
    assigneeUserIds: string[],
  ): Promise<void> {
    if (assigneeUserIds.length === 0) return;
    const membershipCount = await database.membership.count({
      where: {
        householdId,
        userId: { in: assigneeUserIds },
        status: MembershipStatus.ACTIVE,
      },
    });
    if (membershipCount !== assigneeUserIds.length) {
      throw new NotFoundException('Every assignee must be an active household member');
    }
  }

  private normalizeAssignment(
    mode: TaskAssignmentMode | 'EVERYONE' | 'SINGLE' | 'ANY_OF' | 'PRIMARY_BACKUP' | undefined,
    assigneeUserIds: string[],
  ): {
    assignmentMode: TaskAssignmentMode;
    assigneeUserIds: string[];
    assigneeUserId: string | null;
  } {
    const uniqueIds = [...new Set(assigneeUserIds)];
    const assignmentMode = mode
      ? TaskAssignmentMode[mode]
      : uniqueIds.length > 0
        ? TaskAssignmentMode.SINGLE
        : TaskAssignmentMode.EVERYONE;
    const invalid =
      (assignmentMode === TaskAssignmentMode.EVERYONE && uniqueIds.length !== 0) ||
      (assignmentMode === TaskAssignmentMode.SINGLE && uniqueIds.length !== 1) ||
      (assignmentMode === TaskAssignmentMode.ANY_OF && uniqueIds.length < 1) ||
      (assignmentMode === TaskAssignmentMode.PRIMARY_BACKUP && uniqueIds.length < 2);
    if (invalid) {
      throw new ForbiddenException('Assignee count does not match the selected assignment mode');
    }
    return {
      assignmentMode,
      assigneeUserIds: uniqueIds,
      assigneeUserId: uniqueIds[0] ?? null,
    };
  }

  private async resolveMedicationVersion(
    transaction: Prisma.TransactionClient,
    householdId: string,
    petId: string,
    taskType: CareTaskType,
    medicationVersionId?: string,
  ): Promise<{ id: string; snapshot: Prisma.InputJsonObject } | null> {
    if (taskType !== CareTaskType.MEDICATION) {
      if (medicationVersionId) {
        throw new ForbiddenException('Medication version can only be attached to medication tasks');
      }
      return null;
    }
    if (!medicationVersionId) {
      throw new NotFoundException('Medication tasks require a medication version');
    }
    const version = await transaction.medicationVersion.findFirst({
      where: {
        id: medicationVersionId,
        medication: { householdId, petId, archivedAt: null },
      },
      include: { medication: { select: { name: true } } },
    });
    if (!version) {
      throw new NotFoundException('Medication version does not exist for this pet');
    }
    return {
      id: version.id,
      snapshot: {
        medicationName: version.medication.name,
        version: version.version,
        doseValue: version.doseValue.toString(),
        doseUnit: version.doseUnit,
        administrationRoute: version.administrationRoute,
      },
    };
  }

  private parseScheduleRule(value: Prisma.JsonValue): Omit<ScheduleInput, 'timezone' | 'now'> {
    if (!value || typeof value !== 'object' || Array.isArray(value)) {
      throw new NotFoundException('Care plan has an invalid schedule rule');
    }
    const rule = value as Record<string, Prisma.JsonValue | undefined>;
    const scheduleType = rule.type;
    if (
      !['DAILY_FIXED', 'WEEKLY', 'MONTHLY', 'ONCE'].includes(scheduleType as string) ||
      typeof rule.startDate !== 'string' ||
      typeof rule.localTime !== 'string' ||
      typeof rule.windowMinutes !== 'number'
    ) {
      throw new NotFoundException('Care plan has an invalid schedule rule');
    }
    return {
      scheduleType: scheduleType as ScheduleType,
      startDate: rule.startDate,
      localTime: rule.localTime,
      windowMinutes: rule.windowMinutes,
      ...(typeof rule.endDate === 'string' ? { endDate: rule.endDate } : {}),
      ...(Array.isArray(rule.weekdays) && rule.weekdays.every((item) => typeof item === 'number')
        ? { weekdays: rule.weekdays }
        : {}),
      ...(typeof rule.dayOfMonth === 'number' ? { dayOfMonth: rule.dayOfMonth } : {}),
    };
  }

  private parseReminderRule(value: Prisma.JsonValue): {
    upcomingMinutes: number;
    overdueMinutes: number;
    escalationMinutes: number;
  } {
    const rule = value && typeof value === 'object' && !Array.isArray(value) ? value : {};
    const read = (key: string, fallback: number) => {
      const candidate = rule[key];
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

  private planAuditData(plan: {
    name: string;
    assigneeUserId: string | null;
    assignmentMode: TaskAssignmentMode;
    assigneeUserIds: string[];
    medicationVersionId: string | null;
    medicationSnapshot: Prisma.JsonValue | null;
    scheduleRule: Prisma.JsonValue;
    reminderRule: Prisma.JsonValue;
    pausedAt: Date | null;
    endsAt: Date | null;
    version: number;
  }): Prisma.InputJsonObject {
    return {
      name: plan.name,
      assigneeUserId: plan.assigneeUserId,
      assignmentMode: plan.assignmentMode,
      assigneeUserIds: plan.assigneeUserIds,
      medicationVersionId: plan.medicationVersionId,
      medicationSnapshot: plan.medicationSnapshot,
      scheduleRule: plan.scheduleRule,
      reminderRule: plan.reminderRule,
      pausedAt: plan.pausedAt?.toISOString() ?? null,
      endsAt: plan.endsAt?.toISOString() ?? null,
      version: plan.version,
    };
  }

  private async nextHouseholdSequence(
    transaction: Prisma.TransactionClient,
    householdId: string,
  ): Promise<bigint> {
    const household = await transaction.household.update({
      where: { id: householdId },
      data: { changeSeq: { increment: 1 } },
      select: { changeSeq: true },
    });
    return household.changeSeq;
  }
}
