import { ConflictException, GoneException, Injectable, NotFoundException } from '@nestjs/common';
import { MembershipStatus, Prisma, PrismaService } from '@hepet/database';
import type { ListChangesDto } from './dto/list-changes.dto';

function householdNotVisible() {
  return new NotFoundException({
    code: 'HOUSEHOLD_NOT_VISIBLE',
    message: 'Household does not exist or is not visible',
  });
}

@Injectable()
export class SyncService {
  constructor(private readonly prisma: PrismaService) {}

  async changes(userId: string, householdId: string, query: ListChangesDto) {
    await this.requireMembership(this.prisma, userId, householdId);
    const after = this.parseCursor(query.after ?? '0');
    const household = await this.prisma.household.findUnique({
      where: { id: householdId },
      select: { changeSeq: true },
    });
    if (!household) throw householdNotVisible();
    if (after > household.changeSeq) {
      throw new ConflictException({
        code: 'SYNC_CURSOR_AHEAD',
        message: 'Sync cursor is ahead of the household sequence',
      });
    }

    const oldest = await this.prisma.changeEvent.findFirst({
      where: { householdId },
      orderBy: { seq: 'asc' },
      select: { seq: true },
    });
    if (after < household.changeSeq && (!oldest || after < oldest.seq - 1n)) {
      throw new GoneException({
        code: 'SYNC_CURSOR_EXPIRED',
        message: 'Sync cursor is no longer retained; download a fresh snapshot',
        details: { snapshotPath: `/v1/households/${householdId}/sync/snapshot` },
      });
    }

    const limit = query.limit ?? 100;
    const events = await this.prisma.changeEvent.findMany({
      where: {
        householdId,
        seq: { gt: after, lte: household.changeSeq },
      },
      orderBy: { seq: 'asc' },
      take: limit,
      select: {
        seq: true,
        resourceType: true,
        resourceId: true,
        resourceVer: true,
        changeType: true,
        createdAt: true,
      },
    });
    const nextCursor = events.at(-1)?.seq ?? after;
    if (nextCursor === after && nextCursor < household.changeSeq) {
      throw new GoneException({
        code: 'SYNC_CURSOR_EXPIRED',
        message: 'Change history is incomplete; download a fresh snapshot',
      });
    }
    return {
      events: events.map((event) => ({ ...event, seq: event.seq.toString() })),
      nextCursor: nextCursor.toString(),
      householdCursor: household.changeSeq.toString(),
      hasMore: nextCursor < household.changeSeq,
    };
  }

  async snapshot(userId: string, householdId: string) {
    return this.prisma.$transaction(
      async (transaction) => {
        await this.requireMembership(transaction, userId, householdId);
        const household = await transaction.household.findUnique({
          where: { id: householdId },
          select: { id: true, name: true, version: true, changeSeq: true, updatedAt: true },
        });
        if (!household) throw householdNotVisible();
        const now = new Date();
        const taskFrom = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);
        const taskTo = new Date(now.getTime() + 14 * 24 * 60 * 60 * 1000);
        const [memberships, pets, plans, tasks] = await Promise.all([
          transaction.membership.findMany({
            where: { householdId, status: MembershipStatus.ACTIVE },
            orderBy: { joinedAt: 'asc' },
            select: {
              id: true,
              role: true,
              status: true,
              version: true,
              joinedAt: true,
              user: { select: { id: true, nickname: true, avatarUrl: true } },
            },
          }),
          transaction.pet.findMany({
            where: { householdId, deletedAt: null },
            orderBy: { createdAt: 'asc' },
          }),
          transaction.carePlan.findMany({
            where: { householdId },
            orderBy: { createdAt: 'asc' },
          }),
          transaction.careTask.findMany({
            where: {
              householdId,
              scheduledStartAt: { gte: taskFrom, lt: taskTo },
            },
            orderBy: [{ scheduledStartAt: 'asc' }, { id: 'asc' }],
            include: {
              records: {
                orderBy: { createdAt: 'desc' },
                take: 50,
              },
            },
          }),
        ]);
        return {
          cursor: household.changeSeq.toString(),
          generatedAt: now.toISOString(),
          household: { ...household, changeSeq: household.changeSeq.toString() },
          memberships,
          pets,
          plans,
          tasks,
        };
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
  }

  private parseCursor(value: string): bigint {
    try {
      return BigInt(value);
    } catch {
      throw new ConflictException('Invalid sync cursor');
    }
  }

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
  ): Promise<void> {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { id: true },
    });
    if (!membership) throw householdNotVisible();
  }
}
