import { createHash, timingSafeEqual } from 'node:crypto';
import {
  ConflictException,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { Prisma, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';
import type { SetFeatureFlagDto } from './dto/set-feature-flag.dto';

export const featureFlagKeys = ['EXTRA_EXECUTION'] as const;
export type FeatureFlagKey = (typeof featureFlagKeys)[number];

@Injectable()
export class FeatureFlagsService {
  private readonly environment = parseEnvironment();

  constructor(private readonly prisma: PrismaService) {}

  async assertEnabled(
    database: Prisma.TransactionClient | PrismaService,
    key: FeatureFlagKey,
    userId: string,
    householdId: string,
  ): Promise<void> {
    if (!(await this.isEnabled(database, key, userId, householdId))) {
      throw new ServiceUnavailableException({
        code: 'FEATURE_TEMPORARILY_DISABLED',
        message: 'This safety-sensitive capability is temporarily disabled',
      });
    }
  }

  async isEnabled(
    database: Prisma.TransactionClient | PrismaService,
    key: FeatureFlagKey,
    userId: string,
    householdId: string,
  ): Promise<boolean> {
    const scopeKeys = [
      this.scopeKey('GLOBAL'),
      this.scopeKey('HOUSEHOLD', householdId),
      this.scopeKey('USER', userId),
    ];
    const overrides = await database.featureFlag.findMany({
      where: { key, scopeKey: { in: scopeKeys } },
      select: { scopeKey: true, enabled: true },
    });
    const values = new Map(overrides.map((item) => [item.scopeKey, item.enabled]));
    return (
      values.get(this.scopeKey('USER', userId)) ??
      values.get(this.scopeKey('HOUSEHOLD', householdId)) ??
      values.get(this.scopeKey('GLOBAL')) ??
      true
    );
  }

  async set(suppliedSecret: string | undefined, key: FeatureFlagKey, input: SetFeatureFlagDto) {
    this.assertInternalSecret(suppliedSecret);
    if (input.scope === 'GLOBAL' && input.scopeId) {
      throw new ConflictException('GLOBAL scope must not include scopeId');
    }
    if (input.scope !== 'GLOBAL' && !input.scopeId) {
      throw new ConflictException(`${input.scope} scope requires scopeId`);
    }
    const scopeKey = this.scopeKey(input.scope, input.scopeId);
    return this.prisma.$transaction(async (transaction) => {
      const flag = await transaction.featureFlag.upsert({
        where: { key_scopeKey: { key, scopeKey } },
        create: {
          key,
          scopeKey,
          enabled: input.enabled,
          lastRequestId: input.requestId,
        },
        update: {
          enabled: input.enabled,
          lastRequestId: input.requestId,
        },
      });
      await transaction.auditLog.create({
        data: {
          ...(input.scope === 'HOUSEHOLD' ? { householdId: input.scopeId } : {}),
          action: 'FEATURE_FLAG_SET',
          resourceType: 'FEATURE_FLAG',
          resourceId: flag.id,
          afterData: {
            key,
            scope: input.scope,
            scopeId: input.scopeId ?? null,
            enabled: input.enabled,
            requestId: input.requestId,
          },
        },
      });
      return flag;
    });
  }

  private scopeKey(scope: SetFeatureFlagDto['scope'], scopeId?: string): string {
    return `${this.environment.NODE_ENV}:${scope}:${scopeId ?? '*'}`;
  }

  private assertInternalSecret(supplied: string | undefined): void {
    const expected = createHash('sha256').update(this.environment.INTERNAL_ADMIN_SECRET).digest();
    const actual = createHash('sha256')
      .update(supplied ?? '')
      .digest();
    if (!timingSafeEqual(expected, actual)) {
      throw new UnauthorizedException('Invalid internal administration credential');
    }
  }
}
