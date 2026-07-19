import { Injectable, NotFoundException } from '@nestjs/common';
import { MembershipStatus, PrismaService, type Prisma } from '@hepet/database';
import type { CreateAnalyticsEventDto } from './dto/create-analytics-event.dto';
import type { CreateClientErrorDto } from './dto/create-client-error.dto';

@Injectable()
export class AnalyticsService {
  constructor(private readonly prisma: PrismaService) {}

  async record(userId: string, input: CreateAnalyticsEventDto) {
    if (input.householdId) {
      const member = await this.prisma.membership.findFirst({
        where: { userId, householdId: input.householdId, status: MembershipStatus.ACTIVE },
        select: { id: true },
      });
      if (!member) throw new NotFoundException('Household does not exist or is not visible');
    }
    const event = await this.prisma.analyticsEvent.create({
      data: {
        eventName: input.eventName,
        userId,
        ...(input.householdId ? { householdId: input.householdId } : {}),
        platform: input.platform,
        appVersion: input.appVersion,
        occurredAt: new Date(input.occurredAt),
        ...(input.properties
          ? { properties: input.properties as unknown as Prisma.InputJsonObject }
          : {}),
      },
      select: { id: true, receivedAt: true },
    });
    return { accepted: true, ...event };
  }

  async recordClientError(userId: string, input: CreateClientErrorDto) {
    const event = await this.prisma.clientErrorEvent.create({
      data: {
        userId,
        errorCode: input.errorCode,
        screen: input.screen,
        platform: input.platform,
        appVersion: input.appVersion,
        occurredAt: new Date(input.occurredAt),
      },
      select: { id: true, receivedAt: true },
    });
    return { accepted: true, ...event };
  }
}
