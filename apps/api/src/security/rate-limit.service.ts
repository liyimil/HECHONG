import { createHmac } from 'node:crypto';
import { HttpException, HttpStatus, Injectable } from '@nestjs/common';
import { Prisma, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';

@Injectable()
export class RateLimitService {
  private readonly secret = parseEnvironment().RATE_LIMIT_SECRET;

  constructor(private readonly prisma: PrismaService) {}

  async consume(rawKey: string, limit: number, windowSeconds: number): Promise<void> {
    const key = createHmac('sha256', this.secret).update(rawKey).digest('hex');
    const now = new Date();
    const resetBefore = new Date(now.getTime() - windowSeconds * 1000);
    const rows = await this.prisma.$queryRaw<Array<{ count: number }>>(Prisma.sql`
      INSERT INTO "rate_limit_buckets" ("key", "window_started_at", "count", "updated_at")
      VALUES (${key}, ${now}, 1, ${now})
      ON CONFLICT ("key") DO UPDATE SET
        "window_started_at" = CASE
          WHEN "rate_limit_buckets"."window_started_at" < ${resetBefore} THEN ${now}
          ELSE "rate_limit_buckets"."window_started_at"
        END,
        "count" = CASE
          WHEN "rate_limit_buckets"."window_started_at" < ${resetBefore} THEN 1
          ELSE "rate_limit_buckets"."count" + 1
        END,
        "updated_at" = ${now}
      RETURNING "count"
    `);
    const count = rows[0]?.count ?? limit + 1;
    if (count > limit) {
      await this.prisma.securityEvent.create({
        data: { type: 'RATE_LIMIT_EXCEEDED', keyHash: key },
      });
      throw new HttpException(
        {
          code: 'RATE_LIMIT_EXCEEDED',
          message: 'Too many attempts; try again later',
          details: { retryAfterSeconds: windowSeconds },
        },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  }
}
