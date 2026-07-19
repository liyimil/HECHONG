import { createHash, randomBytes, randomInt, randomUUID } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import {
  AUTH_SECURITY_CONFIG,
  CURRENT_PRIVACY_CONSENT_VERSION,
  EXTERNAL_IDENTITY_VERIFIER,
  SMS_CODE_TTL_SECONDS,
  SMS_MAX_ATTEMPTS,
  SMS_PROVIDER,
  type AuthSecurityConfig,
} from './auth.constants';
import { hashOpaqueToken, keyedHash, normalizeMainlandPhone, safeHashEquals } from './auth.crypto';
import { AuthRepository } from './auth.repository';
import { ExternalIdentityVerifier } from './external-identity.verifier';
import { encryptOAuthToken } from './oauth-token.crypto';
import type {
  AuthTokens,
  AccessTokenPayload,
  ExternalProvider,
  VerifiedExternalIdentity,
} from './auth.types';
import type { SmsProvider } from './sms.provider';

export interface RequestCodeResult {
  challengeId: string;
  expiresInSeconds: number;
}

@Injectable()
export class AuthService {
  constructor(
    @Inject(AuthRepository) private readonly repository: AuthRepository,
    @Inject(SMS_PROVIDER) private readonly smsProvider: SmsProvider,
    private readonly jwtService: JwtService,
    @Inject(AUTH_SECURITY_CONFIG) private readonly security: AuthSecurityConfig,
    @Inject(EXTERNAL_IDENTITY_VERIFIER)
    private readonly externalVerifier: ExternalIdentityVerifier,
  ) {}

  oauthAvailability() {
    return this.externalVerifier.availability();
  }

  async createAppleNonce(): Promise<{
    challengeId: string;
    nonce: string;
    expiresInSeconds: number;
  }> {
    const challengeId = randomUUID();
    const nonce = randomBytes(32).toString('base64url');
    const expiresInSeconds = 300;
    await this.repository.createOAuthNonce({
      id: challengeId,
      provider: 'APPLE',
      nonceHash: keyedHash(nonce, this.security.oauthIdentitySecret),
      expiresAt: new Date(Date.now() + expiresInSeconds * 1000),
    });
    return { challengeId, nonce, expiresInSeconds };
  }

  async loginWithWechat(input: {
    code: string;
    consentVersion: string;
    platform: 'ANDROID' | 'IOS';
    deviceId?: string;
  }): Promise<AuthTokens> {
    this.assertCurrentConsent(input.consentVersion);
    const identity = await this.externalVerifier.verifyWechat(input.code);
    return this.completeExternalLogin(identity, input);
  }

  async loginWithApple(input: {
    identityToken: string;
    authorizationCode: string;
    challengeId: string;
    nonce: string;
    consentVersion: string;
    platform: 'ANDROID' | 'IOS';
    deviceId?: string;
  }): Promise<AuthTokens> {
    this.assertCurrentConsent(input.consentVersion);
    const expectedNonce = createHash('sha256').update(input.nonce).digest('hex');
    const identity = await this.externalVerifier.verifyApple({
      identityToken: input.identityToken,
      authorizationCode: input.authorizationCode,
      expectedNonce,
    });
    const consumed = await this.repository.consumeOAuthNonce({
      id: input.challengeId,
      provider: 'APPLE',
      nonceHash: keyedHash(input.nonce, this.security.oauthIdentitySecret),
      now: new Date(),
    });
    if (!consumed) throw new UnauthorizedException('Apple nonce is invalid, expired, or reused');
    return this.completeExternalLogin(identity, input);
  }

  async bindWechat(userId: string, code: string) {
    const identity = await this.externalVerifier.verifyWechat(code);
    return this.bindExternalIdentity(userId, identity);
  }

  async bindApple(
    userId: string,
    input: {
      identityToken: string;
      authorizationCode: string;
      challengeId: string;
      nonce: string;
    },
  ) {
    const identity = await this.externalVerifier.verifyApple({
      identityToken: input.identityToken,
      authorizationCode: input.authorizationCode,
      expectedNonce: createHash('sha256').update(input.nonce).digest('hex'),
    });
    const consumed = await this.repository.consumeOAuthNonce({
      id: input.challengeId,
      provider: 'APPLE',
      nonceHash: keyedHash(input.nonce, this.security.oauthIdentitySecret),
      now: new Date(),
    });
    if (!consumed) throw new UnauthorizedException('Apple nonce is invalid, expired, or reused');
    return this.bindExternalIdentity(userId, identity);
  }

  async unlinkExternalIdentity(userId: string, provider: ExternalProvider) {
    const result = await this.repository.unlinkExternalIdentity(userId, provider, new Date());
    if (result === 'LAST_LOGIN_METHOD') {
      throw new ConflictException('Bind a phone or another login method before unlinking this one');
    }
    if (result === 'NOT_FOUND') throw new ConflictException('Login identity is not bound');
    return { provider, status: result };
  }

  async listExternalIdentities(userId: string) {
    return this.repository.listLoginMethods(userId);
  }

  async requestSmsCode(phoneInput: string, consentVersion: string): Promise<RequestCodeResult> {
    if (consentVersion !== CURRENT_PRIVACY_CONSENT_VERSION) {
      throw new ConflictException('请阅读并同意最新版本的隐私政策');
    }

    const phone = normalizeMainlandPhone(phoneInput);
    const phoneHash = keyedHash(phone, this.security.smsCodeSecret);
    const now = new Date();
    const oneMinuteAgo = new Date(now.getTime() - 60_000);
    const oneDayAgo = new Date(now.getTime() - 86_400_000);
    const [minuteCount, dayCount] = await Promise.all([
      this.repository.countChallengesSince(phoneHash, oneMinuteAgo),
      this.repository.countChallengesSince(phoneHash, oneDayAgo),
    ]);

    if (minuteCount >= 1 || dayCount >= 10) {
      throw new HttpException('验证码请求过于频繁，请稍后再试', HttpStatus.TOO_MANY_REQUESTS);
    }

    const challengeId = randomUUID();
    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    const codeHash = keyedHash(`${challengeId}:${code}`, this.security.smsCodeSecret);
    const expiresAt = new Date(now.getTime() + SMS_CODE_TTL_SECONDS * 1000);

    await this.repository.createChallenge({
      id: challengeId,
      phoneHash,
      codeHash,
      consentVersion,
      expiresAt,
    });

    try {
      await this.smsProvider.sendVerificationCode(phone, code, SMS_CODE_TTL_SECONDS);
    } catch {
      await this.repository.deleteChallenge(challengeId);
      throw new ServiceUnavailableException('验证码发送失败，请稍后再试');
    }

    return { challengeId, expiresInSeconds: SMS_CODE_TTL_SECONDS };
  }

  async verifySmsCode(input: {
    challengeId: string;
    phone: string;
    code: string;
    platform: 'ANDROID' | 'IOS';
    deviceId?: string;
  }): Promise<AuthTokens> {
    const challenge = await this.repository.findChallenge(input.challengeId);
    const now = new Date();

    if (!challenge || challenge.consumedAt || challenge.expiresAt <= now) {
      throw new UnauthorizedException('验证码无效或已过期');
    }
    if (challenge.attempts >= SMS_MAX_ATTEMPTS) {
      throw new UnauthorizedException('验证码尝试次数过多，请重新获取');
    }

    const phone = normalizeMainlandPhone(input.phone);
    const phoneHash = keyedHash(phone, this.security.smsCodeSecret);
    const submittedHash = keyedHash(
      `${input.challengeId}:${input.code}`,
      this.security.smsCodeSecret,
    );
    if (
      !safeHashEquals(challenge.phoneHash, phoneHash) ||
      !safeHashEquals(challenge.codeHash, submittedHash)
    ) {
      await this.repository.incrementChallengeAttempts(input.challengeId);
      throw new UnauthorizedException('验证码无效或已过期');
    }

    const refreshToken = randomBytes(32).toString('base64url');
    const session = await this.repository.consumeChallenge({
      challengeId: input.challengeId,
      phoneHash,
      consentVersion: challenge.consentVersion,
      platform: input.platform,
      refreshTokenHash: hashOpaqueToken(refreshToken),
      now,
      ...(input.deviceId ? { deviceId: input.deviceId } : {}),
    });

    if (!session) {
      throw new ConflictException('验证码已被使用或设备状态发生变化');
    }

    return {
      ...session,
      accessToken: await this.signAccessToken(session.userId, session.deviceId),
      refreshToken,
    };
  }

  async refreshSession(deviceId: string, refreshToken: string): Promise<AuthTokens> {
    const device = await this.repository.findActiveDevice(deviceId);
    const submittedHash = hashOpaqueToken(refreshToken);

    if (!device?.refreshTokenHash || !safeHashEquals(device.refreshTokenHash, submittedHash)) {
      throw new UnauthorizedException('登录状态已失效，请重新登录');
    }

    const nextRefreshToken = randomBytes(32).toString('base64url');
    const rotated = await this.repository.rotateRefreshToken(
      device.id,
      submittedHash,
      hashOpaqueToken(nextRefreshToken),
      new Date(),
    );
    if (!rotated) {
      throw new UnauthorizedException('登录状态已失效，请重新登录');
    }

    return {
      userId: device.userId,
      deviceId: device.id,
      accessToken: await this.signAccessToken(device.userId, device.id),
      refreshToken: nextRefreshToken,
    };
  }

  revokeSession(deviceId: string, userId: string): Promise<boolean> {
    return this.repository.revokeDevice(deviceId, userId, new Date());
  }

  private assertCurrentConsent(consentVersion: string): void {
    if (consentVersion !== CURRENT_PRIVACY_CONSENT_VERSION) {
      throw new ConflictException('Please read and accept the latest privacy policy');
    }
  }

  private async completeExternalLogin(
    identity: VerifiedExternalIdentity,
    input: {
      consentVersion: string;
      platform: 'ANDROID' | 'IOS';
      deviceId?: string;
    },
  ): Promise<AuthTokens> {
    const refreshToken = randomBytes(32).toString('base64url');
    const subjectHash = keyedHash(
      `${identity.provider}:${identity.subject}`,
      this.security.oauthIdentitySecret,
    );
    const session = await this.repository.completeExternalLogin({
      provider: identity.provider,
      subjectHash,
      ...(identity.providerRefreshToken
        ? {
            providerTokenEncrypted: encryptOAuthToken(
              this.security.oauthTokenEncryptionKey,
              identity.providerRefreshToken,
            ),
          }
        : {}),
      consentVersion: input.consentVersion,
      platform: input.platform,
      refreshTokenHash: hashOpaqueToken(refreshToken),
      now: new Date(),
      ...(input.deviceId ? { deviceId: input.deviceId } : {}),
    });
    if (!session) throw new ConflictException('Device belongs to another account');
    return {
      ...session,
      accessToken: await this.signAccessToken(session.userId, session.deviceId),
      refreshToken,
    };
  }

  private async bindExternalIdentity(userId: string, identity: VerifiedExternalIdentity) {
    const result = await this.repository.bindExternalIdentity({
      userId,
      provider: identity.provider,
      subjectHash: keyedHash(
        `${identity.provider}:${identity.subject}`,
        this.security.oauthIdentitySecret,
      ),
      ...(identity.providerRefreshToken
        ? {
            providerTokenEncrypted: encryptOAuthToken(
              this.security.oauthTokenEncryptionKey,
              identity.providerRefreshToken,
            ),
          }
        : {}),
      now: new Date(),
    });
    if (result === 'OWNED_BY_ANOTHER_USER') {
      throw new ForbiddenException('This login identity belongs to another account');
    }
    return { provider: identity.provider, status: result };
  }

  private signAccessToken(userId: string, deviceId: string): Promise<string> {
    const payload: AccessTokenPayload = { sub: userId, deviceId, type: 'access' };
    return this.jwtService.signAsync(payload, {
      secret: this.security.accessTokenSecret,
      expiresIn: '15m',
      jwtid: randomUUID(),
    });
  }
}
