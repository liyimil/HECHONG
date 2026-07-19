import { createHash } from 'node:crypto';
import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';
import type { RegisterPushDeviceDto } from './dto/register-push-device.dto';
import { encryptPushToken, pushTokenDigest } from './push-token.crypto';

export interface PushDeviceResponse {
  deviceId: string;
  platform: string;
  provider: string | null;
  pushEnabled: boolean;
}

export interface RevokedDeviceResponse {
  deviceId: string;
  revokedAt: string;
}

@Injectable()
export class DevicesService {
  private readonly environment = parseEnvironment();

  constructor(private readonly prisma: PrismaService) {}

  register(
    userId: string,
    deviceId: string,
    input: RegisterPushDeviceDto,
  ): Promise<PushDeviceResponse> {
    const tokenHash = pushTokenDigest(this.environment.PUSH_TOKEN_SECRET, input.registrationId);
    const encrypted = encryptPushToken(
      this.environment.PUSH_TOKEN_ENCRYPTION_KEY,
      input.registrationId,
    );
    const requestHash = this.requestHash('REGISTER', deviceId, {
      platform: input.platform,
      provider: input.provider,
      tokenHash,
    });
    return this.mutate(userId, deviceId, input.requestId, requestHash, async (transaction) => {
      const changed = await transaction.device.updateMany({
        where: { id: deviceId, userId, revokedAt: null },
        data: {
          platform: input.platform,
          pushProvider: input.provider,
          pushTokenHash: tokenHash,
          pushTokenEncrypted: encrypted,
          lastSeenAt: new Date(),
        },
      });
      if (changed.count !== 1) throw new NotFoundException('Active device does not exist');
      return {
        deviceId,
        platform: input.platform,
        provider: input.provider,
        pushEnabled: true,
      };
    });
  }

  unregister(userId: string, deviceId: string, requestId: string): Promise<PushDeviceResponse> {
    const requestHash = this.requestHash('UNREGISTER', deviceId, {});
    return this.mutate(userId, deviceId, requestId, requestHash, async (transaction) => {
      const device = await transaction.device.findFirst({
        where: { id: deviceId, userId, revokedAt: null },
      });
      if (!device) throw new NotFoundException('Active device does not exist');
      await transaction.device.update({
        where: { id: deviceId },
        data: {
          pushProvider: null,
          pushTokenHash: null,
          pushTokenEncrypted: null,
          lastSeenAt: new Date(),
        },
      });
      return {
        deviceId,
        platform: device.platform,
        provider: null,
        pushEnabled: false,
      };
    });
  }

  async list(userId: string, currentDeviceId: string) {
    const devices = await this.prisma.device.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        platform: true,
        pushProvider: true,
        lastSeenAt: true,
        revokedAt: true,
        createdAt: true,
      },
    });
    return devices.map((device) => ({ ...device, current: device.id === currentDeviceId }));
  }

  async revokeOther(
    userId: string,
    currentDeviceId: string,
    targetDeviceId: string,
    requestId: string,
  ): Promise<RevokedDeviceResponse> {
    if (currentDeviceId === targetDeviceId) {
      throw new ConflictException('Use logout to revoke the current device');
    }
    const requestHash = this.requestHash('REVOKE_DEVICE', targetDeviceId, {});
    return this.prisma.$transaction(async (transaction) => {
      const target = await transaction.device.findFirst({
        where: { id: targetDeviceId, userId },
      });
      if (!target) throw new NotFoundException('Device does not exist');
      const prior = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId, requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (prior) {
        if (prior.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return prior.responseBody as unknown as RevokedDeviceResponse;
      }
      const revokedAt = target.revokedAt ?? new Date();
      await transaction.device.update({
        where: { id: targetDeviceId },
        data: {
          revokedAt,
          refreshTokenHash: null,
          pushProvider: null,
          pushTokenHash: null,
          pushTokenEncrypted: null,
        },
      });
      const response: RevokedDeviceResponse = {
        deviceId: targetDeviceId,
        revokedAt: revokedAt.toISOString(),
      };
      await transaction.auditLog.create({
        data: {
          actorUserId: userId,
          action: 'LOGIN_DEVICE_REVOKED',
          resourceType: 'DEVICE',
          resourceId: targetDeviceId,
          afterData: { revokedAt: response.revokedAt },
        },
      });
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId,
          requestHash,
          responseCode: 200,
          responseBody: response as unknown as Prisma.InputJsonObject,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }

  private async mutate(
    userId: string,
    deviceId: string,
    requestId: string,
    requestHash: string,
    action: (transaction: Prisma.TransactionClient) => Promise<PushDeviceResponse>,
  ): Promise<PushDeviceResponse> {
    return this.prisma.$transaction(async (transaction) => {
      const ownedDevice = await transaction.device.findFirst({
        where: { id: deviceId, userId, revokedAt: null },
        select: { id: true },
      });
      if (!ownedDevice) throw new NotFoundException('Active device does not exist');
      const prior = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId, requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (prior) {
        if (prior.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return prior.responseBody as unknown as PushDeviceResponse;
      }
      const response = await action(transaction);
      await transaction.auditLog.create({
        data: {
          actorUserId: userId,
          action: response.pushEnabled ? 'PUSH_DEVICE_REGISTERED' : 'PUSH_DEVICE_UNREGISTERED',
          resourceType: 'DEVICE',
          resourceId: deviceId,
          afterData: {
            platform: response.platform,
            provider: response.provider,
            pushEnabled: response.pushEnabled,
          },
        },
      });
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId,
          requestHash,
          responseCode: 200,
          responseBody: response as unknown as Prisma.InputJsonObject,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }

  private requestHash(action: string, deviceId: string, input: object): string {
    return createHash('sha256').update(JSON.stringify({ action, deviceId, input })).digest('hex');
  }
}
