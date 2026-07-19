import { randomUUID } from 'node:crypto';
import { ForbiddenException, HttpException, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { CURRENT_PRIVACY_CONSENT_VERSION, type AuthSecurityConfig } from './auth.constants';
import { hashOpaqueToken } from './auth.crypto';
import {
  AuthRepository,
  type CompleteExternalLoginInput,
  type ConsumeChallengeInput,
  type CreateChallengeInput,
} from './auth.repository';
import { AuthService } from './auth.service';
import { ExternalIdentityVerifier } from './external-identity.verifier';
import type {
  AuthSessionIdentity,
  DeviceSessionData,
  OAuthAvailability,
  VerificationChallengeData,
  VerifiedExternalIdentity,
} from './auth.types';
import type { SmsProvider } from './sms.provider';

class MemoryAuthRepository extends AuthRepository {
  readonly challenges = new Map<string, VerificationChallengeData>();
  readonly devices = new Map<string, DeviceSessionData>();
  readonly nonces = new Map<
    string,
    {
      provider: 'WECHAT' | 'APPLE';
      nonceHash: string;
      expiresAt: Date;
      consumed: boolean;
    }
  >();
  readonly identities = new Map<string, string>();
  lastExternalLoginInput: CompleteExternalLoginInput | null = null;

  createOAuthNonce(input: {
    id: string;
    provider: 'WECHAT' | 'APPLE';
    nonceHash: string;
    expiresAt: Date;
  }): Promise<void> {
    this.nonces.set(input.id, { ...input, consumed: false });
    return Promise.resolve();
  }

  consumeOAuthNonce(input: {
    id: string;
    provider: 'WECHAT' | 'APPLE';
    nonceHash: string;
    now: Date;
  }): Promise<boolean> {
    const nonce = this.nonces.get(input.id);
    if (
      !nonce ||
      nonce.consumed ||
      nonce.provider !== input.provider ||
      nonce.nonceHash !== input.nonceHash ||
      nonce.expiresAt <= input.now
    ) {
      return Promise.resolve(false);
    }
    nonce.consumed = true;
    return Promise.resolve(true);
  }

  completeExternalLogin(input: CompleteExternalLoginInput): Promise<AuthSessionIdentity | null> {
    this.lastExternalLoginInput = input;
    const key = `${input.provider}:${input.subjectHash}`;
    const userId = this.identities.get(key) ?? randomUUID();
    this.identities.set(key, userId);
    const deviceId = input.deviceId ?? randomUUID();
    const existing = this.devices.get(deviceId);
    if (existing && existing.userId !== userId) return Promise.resolve(null);
    this.devices.set(deviceId, {
      id: deviceId,
      userId,
      refreshTokenHash: input.refreshTokenHash,
      revokedAt: null,
    });
    return Promise.resolve({ userId, deviceId });
  }

  bindExternalIdentity(input: {
    userId: string;
    provider: 'WECHAT' | 'APPLE';
    subjectHash: string;
  }): Promise<'BOUND' | 'ALREADY_BOUND' | 'OWNED_BY_ANOTHER_USER'> {
    const key = `${input.provider}:${input.subjectHash}`;
    const existing = this.identities.get(key);
    if (existing && existing !== input.userId) return Promise.resolve('OWNED_BY_ANOTHER_USER');
    if (existing) return Promise.resolve('ALREADY_BOUND');
    this.identities.set(key, input.userId);
    return Promise.resolve('BOUND');
  }

  listLoginMethods(userId: string): Promise<{ phone: boolean; providers: ('WECHAT' | 'APPLE')[] }> {
    return Promise.resolve({
      phone: true,
      providers: [...this.identities.entries()]
        .filter(([, owner]) => owner === userId)
        .map(([key]) => key.split(':')[0] as 'WECHAT' | 'APPLE'),
    });
  }

  unlinkExternalIdentity(): Promise<'UNLINKED' | 'NOT_FOUND' | 'LAST_LOGIN_METHOD'> {
    return Promise.resolve('UNLINKED');
  }

  countChallengesSince(phoneHash: string, since: Date): Promise<number> {
    const count = [...this.challenges.values()].filter(
      (challenge) => challenge.phoneHash === phoneHash && challenge.createdAt >= since,
    ).length;
    return Promise.resolve(count);
  }

  createChallenge(input: CreateChallengeInput): Promise<VerificationChallengeData> {
    const challenge: VerificationChallengeData = {
      ...input,
      attempts: 0,
      consumedAt: null,
      createdAt: new Date(),
    };
    this.challenges.set(challenge.id, challenge);
    return Promise.resolve(challenge);
  }

  deleteChallenge(id: string): Promise<void> {
    this.challenges.delete(id);
    return Promise.resolve();
  }

  findChallenge(id: string): Promise<VerificationChallengeData | null> {
    return Promise.resolve(this.challenges.get(id) ?? null);
  }

  incrementChallengeAttempts(id: string): Promise<number> {
    const challenge = this.challenges.get(id);
    if (!challenge) {
      throw new Error('challenge not found');
    }
    challenge.attempts += 1;
    return Promise.resolve(challenge.attempts);
  }

  consumeChallenge(input: ConsumeChallengeInput): Promise<AuthSessionIdentity | null> {
    const challenge = this.challenges.get(input.challengeId);
    if (!challenge || challenge.consumedAt || challenge.expiresAt <= input.now) {
      return Promise.resolve(null);
    }
    challenge.consumedAt = input.now;
    const deviceId = input.deviceId ?? randomUUID();
    const userId = '55a0eb64-a741-475f-ae45-6f1d11bd7b8a';
    this.devices.set(deviceId, {
      id: deviceId,
      userId,
      refreshTokenHash: input.refreshTokenHash,
      revokedAt: null,
    });
    return Promise.resolve({ userId, deviceId });
  }

  findActiveDevice(id: string): Promise<DeviceSessionData | null> {
    const device = this.devices.get(id);
    return Promise.resolve(device && !device.revokedAt ? device : null);
  }

  rotateRefreshToken(deviceId: string, expectedHash: string, nextHash: string): Promise<boolean> {
    const device = this.devices.get(deviceId);
    if (!device?.refreshTokenHash || device.refreshTokenHash !== expectedHash || device.revokedAt) {
      return Promise.resolve(false);
    }
    device.refreshTokenHash = nextHash;
    return Promise.resolve(true);
  }

  revokeDevice(deviceId: string, userId: string, now: Date): Promise<boolean> {
    const device = this.devices.get(deviceId);
    if (!device || device.userId !== userId || device.revokedAt) {
      return Promise.resolve(false);
    }
    device.revokedAt = now;
    device.refreshTokenHash = null;
    return Promise.resolve(true);
  }
}

class CapturingSmsProvider implements SmsProvider {
  lastMessage: { phone: string; code: string; expiresInSeconds: number } | null = null;

  sendVerificationCode(phone: string, code: string, expiresInSeconds: number): Promise<void> {
    this.lastMessage = { phone, code, expiresInSeconds };
    return Promise.resolve();
  }
}

class StubExternalIdentityVerifier extends ExternalIdentityVerifier {
  availability(): OAuthAvailability {
    return { wechat: true, apple: true };
  }

  verifyWechat(): Promise<VerifiedExternalIdentity> {
    return Promise.resolve({ provider: 'WECHAT', subject: 'wechat-subject' });
  }

  verifyApple(): Promise<VerifiedExternalIdentity> {
    return Promise.resolve({
      provider: 'APPLE',
      subject: 'apple-subject',
      providerRefreshToken: 'apple-refresh-token',
    });
  }
}

describe('AuthService', () => {
  let repository: MemoryAuthRepository;
  let smsProvider: CapturingSmsProvider;
  let service: AuthService;

  beforeEach(() => {
    repository = new MemoryAuthRepository();
    smsProvider = new CapturingSmsProvider();
    const security: AuthSecurityConfig = {
      accessTokenSecret: 'a'.repeat(32),
      smsCodeSecret: 'b'.repeat(32),
      oauthIdentitySecret: 'c'.repeat(32),
      oauthTokenEncryptionKey: 'd'.repeat(64),
    };
    service = new AuthService(
      repository,
      smsProvider,
      new JwtService(),
      security,
      new StubExternalIdentityVerifier(),
    );
  });

  it('requests and verifies a code without storing the raw phone or code', async () => {
    const requested = await service.requestSmsCode('13800138000', CURRENT_PRIVACY_CONSENT_VERSION);
    const message = smsProvider.lastMessage;

    expect(message).not.toBeNull();
    expect(message?.phone).toBe('+8613800138000');
    expect(message?.code).toMatch(/^\d{6}$/);
    const stored = repository.challenges.get(requested.challengeId);
    expect(stored?.phoneHash).not.toContain('13800138000');
    expect(stored?.codeHash).not.toBe(message?.code);

    const tokens = await service.verifySmsCode({
      challengeId: requested.challengeId,
      phone: '13800138000',
      code: message?.code ?? '',
      platform: 'ANDROID',
    });

    expect(tokens.accessToken).toEqual(expect.any(String));
    expect(tokens.refreshToken).toHaveLength(43);
    expect(repository.devices.get(tokens.deviceId)?.refreshTokenHash).toBe(
      hashOpaqueToken(tokens.refreshToken),
    );
  });

  it('rate limits repeated code requests for the same phone', async () => {
    await service.requestSmsCode('13800138000', CURRENT_PRIVACY_CONSENT_VERSION);

    await expect(
      service.requestSmsCode('13800138000', CURRENT_PRIVACY_CONSENT_VERSION),
    ).rejects.toBeInstanceOf(HttpException);
  });

  it('counts a wrong code attempt and rejects it', async () => {
    const requested = await service.requestSmsCode('13800138000', CURRENT_PRIVACY_CONSENT_VERSION);

    await expect(
      service.verifySmsCode({
        challengeId: requested.challengeId,
        phone: '13800138000',
        code: '000000',
        platform: 'ANDROID',
      }),
    ).rejects.toBeInstanceOf(UnauthorizedException);
    expect(repository.challenges.get(requested.challengeId)?.attempts).toBe(1);
  });

  it('rotates refresh tokens and rejects reuse of the old token', async () => {
    const requested = await service.requestSmsCode('13800138000', CURRENT_PRIVACY_CONSENT_VERSION);
    const first = await service.verifySmsCode({
      challengeId: requested.challengeId,
      phone: '13800138000',
      code: smsProvider.lastMessage?.code ?? '',
      platform: 'IOS',
    });

    const second = await service.refreshSession(first.deviceId, first.refreshToken);
    expect(second.refreshToken).not.toBe(first.refreshToken);
    await expect(service.refreshSession(first.deviceId, first.refreshToken)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
  });

  it('uses the verified WeChat subject as the stable account identity', async () => {
    const first = await service.loginWithWechat({
      code: 'one-time-wechat-code',
      consentVersion: CURRENT_PRIVACY_CONSENT_VERSION,
      platform: 'ANDROID',
    });
    const second = await service.loginWithWechat({
      code: 'another-one-time-code',
      consentVersion: CURRENT_PRIVACY_CONSENT_VERSION,
      platform: 'IOS',
    });

    expect(second.userId).toBe(first.userId);
    expect(second.deviceId).not.toBe(first.deviceId);
  });

  it('accepts an Apple nonce once and never depends on an email address', async () => {
    const challenge = await service.createAppleNonce();
    const input = {
      identityToken: 'signed-apple-identity-token',
      authorizationCode: 'one-time-apple-code',
      challengeId: challenge.challengeId,
      nonce: challenge.nonce,
      consentVersion: CURRENT_PRIVACY_CONSENT_VERSION,
      platform: 'IOS' as const,
    };

    const tokens = await service.loginWithApple(input);
    expect(tokens.userId).toEqual(expect.any(String));
    expect(repository.lastExternalLoginInput?.providerTokenEncrypted).not.toContain(
      'apple-refresh-token',
    );
    await expect(service.loginWithApple(input)).rejects.toBeInstanceOf(UnauthorizedException);
  });

  it('refuses to bind an external identity already owned by another account', async () => {
    await service.loginWithWechat({
      code: 'owner-code',
      consentVersion: CURRENT_PRIVACY_CONSENT_VERSION,
      platform: 'ANDROID',
    });

    await expect(
      service.bindWechat('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'collision-code'),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });
});
