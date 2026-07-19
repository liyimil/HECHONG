import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { MembershipRole, MembershipStatus, Prisma, PrismaService } from '@hepet/database';

const exportRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];
const columns = [
  'entity_type',
  'entity_id',
  'parent_id',
  'event_type',
  'scheduled_at',
  'performed_at',
  'actor_user_id',
  'status',
  'name',
  'task_type',
  'risk_level',
  'value_json',
] as const;

type ExportRow = Record<(typeof columns)[number], string>;

@Injectable()
export class ExportsService {
  constructor(private readonly prisma: PrismaService) {}

  async csv(userId: string, householdId: string): Promise<string> {
    const rows = await this.prisma.$transaction(
      async (transaction) => {
        const membership = await transaction.membership.findFirst({
          where: { userId, householdId, status: MembershipStatus.ACTIVE },
          select: { role: true },
        });
        if (!membership) throw new NotFoundException('Household does not exist or is not visible');
        if (!exportRoles.includes(membership.role)) {
          throw new ForbiddenException('Current role cannot export complete household data');
        }
        const household = await transaction.household.findUnique({ where: { id: householdId } });
        if (!household) throw new NotFoundException('Household does not exist');
        const [pets, tasks] = await Promise.all([
          transaction.pet.findMany({ where: { householdId }, orderBy: { createdAt: 'asc' } }),
          transaction.careTask.findMany({
            where: { householdId },
            orderBy: [{ scheduledStartAt: 'asc' }, { id: 'asc' }],
            include: { records: { orderBy: { createdAt: 'asc' } } },
          }),
        ]);
        const result: ExportRow[] = [
          this.row({
            entity_type: 'household',
            entity_id: household.id,
            name: household.name,
            status: 'ACTIVE',
            value_json: JSON.stringify({ version: household.version }),
          }),
        ];
        for (const pet of pets) {
          result.push(
            this.row({
              entity_type: 'pet',
              entity_id: pet.id,
              parent_id: householdId,
              name: pet.name,
              status: pet.deletedAt ? 'DELETED' : 'ACTIVE',
              value_json: JSON.stringify({
                species: pet.species,
                birthDate: pet.birthDate?.toISOString().slice(0, 10) ?? null,
                weightGrams: pet.weightGrams,
                version: pet.version,
              }),
            }),
          );
        }
        for (const task of tasks) {
          result.push(
            this.row({
              entity_type: 'care_task',
              entity_id: task.id,
              parent_id: task.petId,
              scheduled_at: task.scheduledStartAt.toISOString(),
              status: task.status,
              name: task.name,
              task_type: task.taskType,
              risk_level: task.riskLevel,
              value_json: JSON.stringify({
                scheduledEndAt: task.scheduledEndAt.toISOString(),
                completedAt: task.completedAt?.toISOString() ?? null,
                assigneeUserIds: task.assigneeUserIds,
                medicationSnapshot: task.medicationSnapshot,
                version: task.version,
              }),
            }),
          );
          for (const record of task.records) {
            result.push(
              this.row({
                entity_type: 'care_record',
                entity_id: record.id,
                parent_id: task.id,
                event_type: record.type,
                performed_at: record.performedAt.toISOString(),
                actor_user_id: record.actorUserId,
                status: record.validity,
                task_type: task.taskType,
                risk_level: task.riskLevel,
                value_json: JSON.stringify({
                  source: record.source,
                  reasonCode: record.reasonCode,
                  replacesRecordId: record.replacesRecordId,
                }),
              }),
            );
          }
        }
        return result;
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
    return [
      columns.join(','),
      ...rows.map((row) => columns.map((key) => this.cell(row[key])).join(',')),
    ].join('\r\n');
  }

  private row(values: Partial<ExportRow>): ExportRow {
    return Object.fromEntries(columns.map((column) => [column, values[column] ?? ''])) as ExportRow;
  }

  private cell(value: string): string {
    const safe = /^[=+\-@]/.test(value) ? `'${value}` : value;
    return `"${safe.replaceAll('"', '""')}"`;
  }
}
