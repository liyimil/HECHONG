import { createHash, timingSafeEqual } from 'node:crypto';
import {
  HttpException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { EntitlementSource, MembershipStatus, Prisma, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';
import type { GrantTestEntitlementDto } from './dto/grant-test-entitlement.dto';

const freeLimits = {
  pets: 1,
  activeMembers: 2,
  plansPerPet: 3,
  medicationsPerPet: 1,
} as const;

@Injectable()
export class EntitlementsService {
  private readonly environment = parseEnvironment();

  constructor(private readonly prisma: PrismaService) {}

  async grantTestEntitlement(
    suppliedSecret: string | undefined,
    householdId: string,
    input: GrantTestEntitlementDto,
  ) {
    this.assertInternalSecret(suppliedSecret);
    const referenceKey = `TEST_GRANT:${input.requestId}`;
    return this.prisma.$transaction(async (transaction) => {
      const prior = await transaction.entitlement.findUnique({ where: { referenceKey } });
      if (prior) return prior;
      const household = await transaction.household.findFirst({
        where: { id: householdId, deletionRequestedAt: null },
        select: { id: true },
      });
      if (!household) throw new NotFoundException('Household does not exist');
      const startsAt = new Date();
      const entitlement = await transaction.entitlement.create({
        data: {
          referenceKey,
          householdId,
          source: EntitlementSource.TEST_GRANT,
          startsAt,
          endsAt: new Date(startsAt.getTime() + input.durationDays * 24 * 60 * 60 * 1000),
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          action: 'TEST_ENTITLEMENT_GRANTED',
          resourceType: 'ENTITLEMENT',
          resourceId: entitlement.id,
          afterData: {
            source: entitlement.source,
            startsAt: entitlement.startsAt.toISOString(),
            endsAt: entitlement.endsAt?.toISOString() ?? null,
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'HOUSEHOLD',
          aggregateId: householdId,
          eventType: 'ENTITLEMENT_CHANGED',
          payload: { householdId, entitlementId: entitlement.id },
        },
      });
      return entitlement;
    });
  }

  async current(userId: string, householdId: string) {
    const membership = await this.prisma.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { id: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
    const family = await this.activeFamilyEntitlement(this.prisma, householdId);
    return {
      tier: family ? 'FAMILY' : 'FREE',
      historyReadable: true,
      entitlement: family,
      freeLimits,
    };
  }

  async assertCanAddPet(database: Prisma.TransactionClient, householdId: string): Promise<void> {
    if (await this.hasFamily(database, householdId)) return;
    const count = await database.pet.count({ where: { householdId, deletedAt: null } });
    if (count >= freeLimits.pets) this.limitExceeded('PET_LIMIT_REACHED');
  }

  async assertCanAddMember(database: Prisma.TransactionClient, householdId: string): Promise<void> {
    if (await this.hasFamily(database, householdId)) return;
    const count = await database.membership.count({
      where: { householdId, status: MembershipStatus.ACTIVE },
    });
    if (count >= freeLimits.activeMembers) this.limitExceeded('MEMBER_LIMIT_REACHED');
  }

  async assertCanAddPlan(
    database: Prisma.TransactionClient,
    householdId: string,
    petId: string,
  ): Promise<void> {
    if (await this.hasFamily(database, householdId)) return;
    const count = await database.carePlan.count({ where: { householdId, petId } });
    if (count >= freeLimits.plansPerPet) this.limitExceeded('PLAN_LIMIT_REACHED');
  }

  async assertCanAddMedication(
    database: Prisma.TransactionClient,
    householdId: string,
    petId: string,
  ): Promise<void> {
    if (await this.hasFamily(database, householdId)) return;
    const count = await database.medication.count({
      where: { householdId, petId, archivedAt: null },
    });
    if (count >= freeLimits.medicationsPerPet) this.limitExceeded('MEDICATION_LIMIT_REACHED');
  }

  async historyBoundary(householdId: string): Promise<Date | null> {
    const previouslyEntitled = await this.prisma.entitlement.findFirst({
      where: { householdId, startsAt: { lte: new Date() } },
      select: { id: true },
    });
    return previouslyEntitled ? null : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
  }

  private async hasFamily(
    database: Prisma.TransactionClient,
    householdId: string,
  ): Promise<boolean> {
    return (await this.activeFamilyEntitlement(database, householdId)) !== null;
  }

  private activeFamilyEntitlement(
    database: Prisma.TransactionClient | PrismaService,
    householdId: string,
  ) {
    const now = new Date();
    return database.entitlement.findFirst({
      where: {
        householdId,
        startsAt: { lte: now },
        revokedAt: null,
        OR: [{ endsAt: null }, { endsAt: { gt: now } }],
      },
      orderBy: { createdAt: 'desc' },
      select: { id: true, source: true, startsAt: true, endsAt: true },
    });
  }

  private limitExceeded(code: string): never {
    throw new HttpException(
      {
        code,
        message: 'Free household limit reached; existing history remains readable',
      },
      402,
    );
  }

  private assertInternalSecret(supplied: string | undefined): void {
    const expectedDigest = createHash('sha256')
      .update(this.environment.INTERNAL_ADMIN_SECRET)
      .digest();
    const suppliedDigest = createHash('sha256')
      .update(supplied ?? '')
      .digest();
    if (!timingSafeEqual(expectedDigest, suppliedDigest)) {
      throw new UnauthorizedException('Invalid internal administration credential');
    }
  }
}
