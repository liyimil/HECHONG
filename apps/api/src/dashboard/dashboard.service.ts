import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { CareRecordType, CareTaskStatus, MembershipStatus, PrismaService } from '@hepet/database';
import { DateTime } from 'luxon';
import type { TimelineQueryDto } from './dto/timeline-query.dto';
import type { TodayQueryDto } from './dto/today-query.dto';
import { EntitlementsService } from '../entitlements/entitlements.service';

function medicationDetails(snapshot: unknown) {
  if (!snapshot || typeof snapshot !== 'object' || Array.isArray(snapshot)) return null;
  const { medicationName, doseValue, doseUnit, administrationRoute } = snapshot as Record<
    string,
    unknown
  >;
  if (
    typeof medicationName !== 'string' ||
    typeof doseValue !== 'string' ||
    typeof doseUnit !== 'string' ||
    typeof administrationRoute !== 'string'
  ) {
    return null;
  }
  return { medicationName, doseValue, doseUnit, administrationRoute };
}

interface TimelineCursor {
  createdAt: string;
  id: string;
}

@Injectable()
export class DashboardService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly entitlements: EntitlementsService,
  ) {}

  async today(userId: string, householdId: string, query: TodayQueryDto) {
    const role = await this.requireMembership(userId, householdId);
    const timezone = query.timezone ?? 'Asia/Shanghai';
    const localNow = DateTime.now().setZone(timezone);
    if (!localNow.isValid) throw new ConflictException('Timezone is invalid');
    const day = query.date
      ? DateTime.fromISO(query.date, { zone: timezone }).startOf('day')
      : localNow.startOf('day');
    if (!day.isValid) throw new ConflictException('Date is invalid');
    const from = day.toUTC().toJSDate();
    const to = day.plus({ days: 1 }).toUTC().toJSDate();
    const now = new Date();
    const [pets, tasks, primaryRecords, recentAudit] = await Promise.all([
      this.prisma.pet.findMany({
        where: { householdId, deletedAt: null },
        orderBy: { createdAt: 'asc' },
        select: { id: true, name: true, avatarUrl: true, species: true },
      }),
      this.prisma.careTask.findMany({
        where: {
          householdId,
          scheduledStartAt: { gte: from, lt: to },
          ...(query.petId ? { petId: query.petId } : {}),
        },
        orderBy: [{ scheduledStartAt: 'asc' }, { id: 'asc' }],
        include: {
          pet: { select: { id: true, name: true, avatarUrl: true } },
          assignee: { select: { id: true, nickname: true } },
          records: {
            where: { validity: 'VALID' },
            orderBy: { createdAt: 'desc' },
            take: 1,
            include: { actor: { select: { id: true, nickname: true } } },
          },
        },
      }),
      this.prisma.careRecord.findMany({
        where: {
          validity: 'VALID',
          type: { in: [CareRecordType.COMPLETION, CareRecordType.CORRECTION] },
          task: {
            householdId,
            scheduledStartAt: { gte: from, lt: to },
            ...(query.petId ? { petId: query.petId } : {}),
          },
        },
        orderBy: { createdAt: 'desc' },
        include: { actor: { select: { id: true, nickname: true } } },
      }),
      this.prisma.auditLog.findFirst({
        where: { householdId },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        include: { actor: { select: { id: true, nickname: true } } },
      }),
    ]);
    const primaryRecordsByTaskId = new Map(
      primaryRecords.map((record) => [record.taskId, record] as const),
    );
    const items = tasks.map((task) => {
      const displayStatus = this.displayStatus(
        task.status,
        task.scheduledStartAt,
        task.scheduledEndAt,
        now,
      );
      const record = task.records[0];
      const primaryRecord = primaryRecordsByTaskId.get(task.id);
      return {
        id: task.id,
        version: task.version,
        name: task.name,
        taskType: task.taskType,
        riskLevel: task.riskLevel,
        medicationSnapshot:
          task.taskType === 'MEDICATION' ? medicationDetails(task.medicationSnapshot) : null,
        assignmentMode: task.assignmentMode,
        assigneeCount: task.assigneeUserIds.length,
        status: task.status,
        displayStatus,
        scheduledStartAt: task.scheduledStartAt,
        scheduledEndAt: task.scheduledEndAt,
        pet: task.pet,
        assignee: task.assignee,
        latestRecord: record
          ? {
              id: record.id,
              type: record.type,
              performedAt: record.performedAt,
              actor: record.actor,
            }
          : null,
        primaryRecord: primaryRecord
          ? {
              id: primaryRecord.id,
              type: primaryRecord.type,
              performedAt: primaryRecord.performedAt,
              actor: primaryRecord.actor,
            }
          : null,
      };
    });
    const eligible = items.filter((item) => item.status !== CareTaskStatus.CANCELED);
    const completed = eligible.filter((item) => item.status === CareTaskStatus.COMPLETED).length;
    return {
      householdId,
      canManageTasks: role === 'CREATOR' || role === 'ADMIN',
      date: day.toISODate(),
      timezone,
      generatedAt: now,
      pets,
      selectedPetId: query.petId ?? null,
      progress: {
        completed,
        total: eligible.length,
        ratio: eligible.length === 0 ? 0 : completed / eligible.length,
      },
      urgentTasks: items.filter((item) => ['ACTIVE', 'OVERDUE'].includes(item.displayStatus)),
      tasks: items,
      recentActivity: recentAudit
        ? {
            id: recentAudit.id,
            action: recentAudit.action,
            resourceType: recentAudit.resourceType,
            resourceId: recentAudit.resourceId,
            occurredAt: recentAudit.createdAt,
            actor: recentAudit.actor,
          }
        : null,
    };
  }

  async timeline(userId: string, householdId: string, query: TimelineQueryDto) {
    await this.requireMembership(userId, householdId);
    const cursor = query.cursor ? this.decodeCursor(query.cursor) : null;
    const since = await this.entitlements.historyBoundary(householdId);
    const logs = await this.prisma.auditLog.findMany({
      where: {
        householdId,
        ...(since ? { createdAt: { gte: since } } : {}),
        ...(cursor
          ? {
              AND: [
                {
                  OR: [
                    { createdAt: { lt: new Date(cursor.createdAt) } },
                    { createdAt: new Date(cursor.createdAt), id: { lt: cursor.id } },
                  ],
                },
              ],
            }
          : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
      include: { actor: { select: { id: true, nickname: true } } },
    });
    const hasMore = logs.length > query.limit;
    const page = logs.slice(0, query.limit);
    const names = await this.resourceNames(page);
    const last = page.at(-1);
    return {
      items: page.map((log) => ({
        id: log.id,
        action: log.action,
        resourceType: log.resourceType,
        resourceId: log.resourceId,
        resourceName: names.get(`${log.resourceType}:${log.resourceId}`) ?? null,
        occurredAt: log.createdAt,
        actor: log.actor,
      })),
      nextCursor:
        hasMore && last
          ? Buffer.from(
              JSON.stringify({ createdAt: last.createdAt.toISOString(), id: last.id }),
            ).toString('base64url')
          : null,
      historyScope: since ? 'LAST_30_DAYS' : 'PERMANENT',
    };
  }

  private async resourceNames(
    logs: Array<{ resourceType: string; resourceId: string }>,
  ): Promise<Map<string, string>> {
    const taskIds = logs
      .filter((log) => log.resourceType === 'CARE_TASK')
      .map((log) => log.resourceId);
    const planIds = logs
      .filter((log) => log.resourceType === 'CARE_PLAN')
      .map((log) => log.resourceId);
    const petIds = logs.filter((log) => log.resourceType === 'PET').map((log) => log.resourceId);
    const recordIds = logs
      .filter((log) => log.resourceType === 'CARE_RECORD')
      .map((log) => log.resourceId);
    const [tasks, plans, pets, records] = await Promise.all([
      this.prisma.careTask.findMany({
        where: { id: { in: taskIds } },
        select: { id: true, name: true },
      }),
      this.prisma.carePlan.findMany({
        where: { id: { in: planIds } },
        select: { id: true, name: true },
      }),
      this.prisma.pet.findMany({ where: { id: { in: petIds } }, select: { id: true, name: true } }),
      this.prisma.careRecord.findMany({
        where: { id: { in: recordIds } },
        select: { id: true, task: { select: { name: true } } },
      }),
    ]);
    return new Map([
      ...tasks.map((item) => [`CARE_TASK:${item.id}`, item.name] as const),
      ...plans.map((item) => [`CARE_PLAN:${item.id}`, item.name] as const),
      ...pets.map((item) => [`PET:${item.id}`, item.name] as const),
      ...records.map((item) => [`CARE_RECORD:${item.id}`, item.task.name] as const),
    ]);
  }

  private decodeCursor(value: string): TimelineCursor {
    try {
      const parsed = JSON.parse(
        Buffer.from(value, 'base64url').toString('utf8'),
      ) as Partial<TimelineCursor>;
      if (!parsed.createdAt || !parsed.id || Number.isNaN(Date.parse(parsed.createdAt)))
        throw new Error();
      return { createdAt: parsed.createdAt, id: parsed.id };
    } catch {
      throw new ConflictException('Timeline cursor is invalid');
    }
  }

  private async requireMembership(userId: string, householdId: string) {
    const membership = await this.prisma.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) {
      throw new NotFoundException({
        code: 'HOUSEHOLD_NOT_VISIBLE',
        message: 'Household does not exist or is not visible',
      });
    }
    return membership.role;
  }

  private displayStatus(status: CareTaskStatus, startsAt: Date, endsAt: Date, now: Date): string {
    if (status === CareTaskStatus.COMPLETED) return 'COMPLETED';
    if (status === CareTaskStatus.SKIPPED) return 'SKIPPED';
    if (status === CareTaskStatus.CANCELED) return 'CANCELED';
    if (endsAt < now || status === CareTaskStatus.OVERDUE) return 'OVERDUE';
    if (startsAt <= now || status === CareTaskStatus.ACTIVE) return 'ACTIVE';
    return 'SCHEDULED';
  }
}
