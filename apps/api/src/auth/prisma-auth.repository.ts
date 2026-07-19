import { randomUUID } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { ExternalIdentityProvider, Prisma, PrismaService } from '@hepet/database';
import type {
  AuthSessionIdentity,
  DeviceSessionData,
  VerificationChallengeData,
} from './auth.types';
import {
  AuthRepository,
  type CompleteExternalLoginInput,
  type ConsumeChallengeInput,
  type CreateChallengeInput,
} from './auth.repository';

@Injectable()
export class PrismaAuthRepository extends AuthRepository {
  constructor(private readonly prisma: PrismaService) {
    super();
  }

  async createOAuthNonce(input: {
    id: string;
    provider: 'WECHAT' | 'APPLE';
    nonceHash: string;
    expiresAt: Date;
  }): Promise<void> {
    await this.prisma.oAuthNonceChallenge.create({
      data: {
        ...input,
        provider: ExternalIdentityProvider[input.provider],
      },
    });
  }

  async consumeOAuthNonce(input: {
    id: string;
    provider: 'WECHAT' | 'APPLE';
    nonceHash: string;
    now: Date;
  }): Promise<boolean> {
    const consumed = await this.prisma.oAuthNonceChallenge.updateMany({
      where: {
        id: input.id,
        provider: ExternalIdentityProvider[input.provider],
        nonceHash: input.nonceHash,
        consumedAt: null,
        expiresAt: { gt: input.now },
      },
      data: { consumedAt: input.now },
    });
    return consumed.count === 1;
  }

  completeExternalLogin(input: CompleteExternalLoginInput): Promise<AuthSessionIdentity | null> {
    return this.prisma.$transaction(async (transaction) => {
      const identity = await transaction.externalIdentity.upsert({
        where: {
          provider_subjectHash: {
            provider: ExternalIdentityProvider[input.provider],
            subjectHash: input.subjectHash,
          },
        },
        create: {
          provider: ExternalIdentityProvider[input.provider],
          subjectHash: input.subjectHash,
          ...(input.providerTokenEncrypted
            ? { providerTokenEncrypted: input.providerTokenEncrypted }
            : {}),
          user: { create: { nickname: '新用户' } },
        },
        update: input.providerTokenEncrypted
          ? { providerTokenEncrypted: input.providerTokenEncrypted }
          : {},
        select: { userId: true, user: { select: { deletionRequestedAt: true } } },
      });
      if (identity.user.deletionRequestedAt) return null;
      await transaction.privacyConsent.upsert({
        where: { userId_version: { userId: identity.userId, version: input.consentVersion } },
        create: {
          userId: identity.userId,
          version: input.consentVersion,
          acceptedAt: input.now,
        },
        update: { revokedAt: null },
      });
      let deviceId = input.deviceId;
      if (deviceId) {
        const existing = await transaction.device.findUnique({
          where: { id: deviceId },
          select: { userId: true },
        });
        if (existing && existing.userId !== identity.userId) return null;
      } else {
        deviceId = randomUUID();
      }
      await transaction.device.upsert({
        where: { id: deviceId },
        create: {
          id: deviceId,
          userId: identity.userId,
          platform: input.platform,
          refreshTokenHash: input.refreshTokenHash,
          lastSeenAt: input.now,
        },
        update: {
          platform: input.platform,
          refreshTokenHash: input.refreshTokenHash,
          lastSeenAt: input.now,
          revokedAt: null,
        },
      });
      return { userId: identity.userId, deviceId };
    });
  }

  async bindExternalIdentity(input: {
    userId: string;
    provider: 'WECHAT' | 'APPLE';
    subjectHash: string;
    providerTokenEncrypted?: string;
    now: Date;
  }): Promise<'BOUND' | 'ALREADY_BOUND' | 'OWNED_BY_ANOTHER_USER'> {
    const provider = ExternalIdentityProvider[input.provider];
    const existing = await this.prisma.externalIdentity.findUnique({
      where: { provider_subjectHash: { provider, subjectHash: input.subjectHash } },
      select: { userId: true },
    });
    if (existing) {
      if (existing.userId !== input.userId) return 'OWNED_BY_ANOTHER_USER';
      if (input.providerTokenEncrypted) {
        await this.prisma.externalIdentity.update({
          where: { provider_subjectHash: { provider, subjectHash: input.subjectHash } },
          data: { providerTokenEncrypted: input.providerTokenEncrypted },
        });
      }
      return 'ALREADY_BOUND';
    }
    try {
      await this.prisma.$transaction([
        this.prisma.externalIdentity.create({
          data: {
            userId: input.userId,
            provider,
            subjectHash: input.subjectHash,
            ...(input.providerTokenEncrypted
              ? { providerTokenEncrypted: input.providerTokenEncrypted }
              : {}),
          },
        }),
        this.prisma.auditLog.create({
          data: {
            actorUserId: input.userId,
            action: 'LOGIN_IDENTITY_BOUND',
            resourceType: 'USER',
            resourceId: input.userId,
            afterData: { provider, boundAt: input.now.toISOString() },
          },
        }),
      ]);
      return 'BOUND';
    } catch (error) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
        return 'OWNED_BY_ANOTHER_USER';
      }
      throw error;
    }
  }

  async listLoginMethods(
    userId: string,
  ): Promise<{ phone: boolean; providers: ('WECHAT' | 'APPLE')[] }> {
    const [user, identities] = await Promise.all([
      this.prisma.user.findUnique({ where: { id: userId }, select: { phoneHash: true } }),
      this.prisma.externalIdentity.findMany({
        where: { userId },
        select: { provider: true },
        orderBy: { createdAt: 'asc' },
      }),
    ]);
    return {
      phone: Boolean(user?.phoneHash),
      providers: identities.map((identity) => identity.provider),
    };
  }

  unlinkExternalIdentity(
    userId: string,
    externalProvider: 'WECHAT' | 'APPLE',
    now: Date,
  ): Promise<'UNLINKED' | 'NOT_FOUND' | 'LAST_LOGIN_METHOD'> {
    return this.prisma.$transaction(async (transaction) => {
      const [user, identityCount] = await Promise.all([
        transaction.user.findUnique({ where: { id: userId }, select: { phoneHash: true } }),
        transaction.externalIdentity.count({ where: { userId } }),
      ]);
      if (!user) return 'NOT_FOUND';
      if (!user.phoneHash && identityCount <= 1) return 'LAST_LOGIN_METHOD';
      const provider = ExternalIdentityProvider[externalProvider];
      const deleted = await transaction.externalIdentity.deleteMany({
        where: { userId, provider },
      });
      if (deleted.count === 0) return 'NOT_FOUND';
      await transaction.auditLog.create({
        data: {
          actorUserId: userId,
          action: 'LOGIN_IDENTITY_UNLINKED',
          resourceType: 'USER',
          resourceId: userId,
          afterData: { provider, unlinkedAt: now.toISOString() },
        },
      });
      return 'UNLINKED';
    });
  }

  countChallengesSince(phoneHash: string, since: Date): Promise<number> {
    return this.prisma.verificationChallenge.count({
      where: { phoneHash, createdAt: { gte: since } },
    });
  }

  createChallenge(input: CreateChallengeInput): Promise<VerificationChallengeData> {
    return this.prisma.verificationChallenge.create({ data: input });
  }

  async deleteChallenge(id: string): Promise<void> {
    await this.prisma.verificationChallenge.deleteMany({ where: { id, consumedAt: null } });
  }

  findChallenge(id: string): Promise<VerificationChallengeData | null> {
    return this.prisma.verificationChallenge.findUnique({ where: { id } });
  }

  async incrementChallengeAttempts(id: string): Promise<number> {
    const challenge = await this.prisma.verificationChallenge.update({
      where: { id },
      data: { attempts: { increment: 1 } },
      select: { attempts: true },
    });
    return challenge.attempts;
  }

  consumeChallenge(input: ConsumeChallengeInput): Promise<AuthSessionIdentity | null> {
    return this.prisma.$transaction(async (transaction) => {
      const consumed = await transaction.verificationChallenge.updateMany({
        where: {
          id: input.challengeId,
          phoneHash: input.phoneHash,
          consumedAt: null,
          expiresAt: { gt: input.now },
        },
        data: { consumedAt: input.now },
      });

      if (consumed.count !== 1) {
        return null;
      }

      const user = await transaction.user.upsert({
        where: { phoneHash: input.phoneHash },
        create: { phoneHash: input.phoneHash, nickname: '新用户' },
        update: {},
        select: { id: true, deletionRequestedAt: true },
      });
      if (user.deletionRequestedAt) return null;

      await transaction.privacyConsent.upsert({
        where: { userId_version: { userId: user.id, version: input.consentVersion } },
        create: { userId: user.id, version: input.consentVersion, acceptedAt: input.now },
        update: { revokedAt: null },
      });

      let deviceId = input.deviceId;
      if (deviceId) {
        const existingDevice = await transaction.device.findUnique({
          where: { id: deviceId },
          select: { userId: true },
        });
        if (existingDevice && existingDevice.userId !== user.id) {
          return null;
        }
      } else {
        deviceId = randomUUID();
      }

      await transaction.device.upsert({
        where: { id: deviceId },
        create: {
          id: deviceId,
          userId: user.id,
          platform: input.platform,
          refreshTokenHash: input.refreshTokenHash,
          lastSeenAt: input.now,
        },
        update: {
          platform: input.platform,
          refreshTokenHash: input.refreshTokenHash,
          lastSeenAt: input.now,
          revokedAt: null,
        },
      });

      return { userId: user.id, deviceId };
    });
  }

  findActiveDevice(id: string): Promise<DeviceSessionData | null> {
    return this.prisma.device.findFirst({
      where: { id, revokedAt: null },
      select: { id: true, userId: true, refreshTokenHash: true, revokedAt: true },
    });
  }

  async rotateRefreshToken(
    deviceId: string,
    expectedHash: string,
    nextHash: string,
    now: Date,
  ): Promise<boolean> {
    const updated = await this.prisma.device.updateMany({
      where: { id: deviceId, refreshTokenHash: expectedHash, revokedAt: null },
      data: { refreshTokenHash: nextHash, lastSeenAt: now },
    });
    return updated.count === 1;
  }

  async revokeDevice(deviceId: string, userId: string, now: Date): Promise<boolean> {
    const revoked = await this.prisma.device.updateMany({
      where: { id: deviceId, userId, revokedAt: null },
      data: { revokedAt: now, refreshTokenHash: null },
    });
    return revoked.count === 1;
  }
}
