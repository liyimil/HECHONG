import type {
  AuthSessionIdentity,
  DeviceSessionData,
  ExternalProvider,
  VerificationChallengeData,
} from './auth.types';

export interface CreateChallengeInput {
  id: string;
  phoneHash: string;
  codeHash: string;
  consentVersion: string;
  expiresAt: Date;
}

export interface ConsumeChallengeInput {
  challengeId: string;
  phoneHash: string;
  consentVersion: string;
  deviceId?: string;
  platform: 'ANDROID' | 'IOS';
  refreshTokenHash: string;
  now: Date;
}

export interface CompleteExternalLoginInput {
  provider: ExternalProvider;
  subjectHash: string;
  providerTokenEncrypted?: string;
  consentVersion: string;
  deviceId?: string;
  platform: 'ANDROID' | 'IOS';
  refreshTokenHash: string;
  now: Date;
}

export abstract class AuthRepository {
  abstract countChallengesSince(phoneHash: string, since: Date): Promise<number>;
  abstract createChallenge(input: CreateChallengeInput): Promise<VerificationChallengeData>;
  abstract deleteChallenge(id: string): Promise<void>;
  abstract findChallenge(id: string): Promise<VerificationChallengeData | null>;
  abstract incrementChallengeAttempts(id: string): Promise<number>;
  abstract consumeChallenge(input: ConsumeChallengeInput): Promise<AuthSessionIdentity | null>;
  abstract createOAuthNonce(input: {
    id: string;
    provider: ExternalProvider;
    nonceHash: string;
    expiresAt: Date;
  }): Promise<void>;
  abstract consumeOAuthNonce(input: {
    id: string;
    provider: ExternalProvider;
    nonceHash: string;
    now: Date;
  }): Promise<boolean>;
  abstract completeExternalLogin(
    input: CompleteExternalLoginInput,
  ): Promise<AuthSessionIdentity | null>;
  abstract bindExternalIdentity(input: {
    userId: string;
    provider: ExternalProvider;
    subjectHash: string;
    providerTokenEncrypted?: string;
    now: Date;
  }): Promise<'BOUND' | 'ALREADY_BOUND' | 'OWNED_BY_ANOTHER_USER'>;
  abstract listLoginMethods(
    userId: string,
  ): Promise<{ phone: boolean; providers: ExternalProvider[] }>;
  abstract unlinkExternalIdentity(
    userId: string,
    provider: ExternalProvider,
    now: Date,
  ): Promise<'UNLINKED' | 'NOT_FOUND' | 'LAST_LOGIN_METHOD'>;
  abstract findActiveDevice(id: string): Promise<DeviceSessionData | null>;
  abstract rotateRefreshToken(
    deviceId: string,
    expectedHash: string,
    nextHash: string,
    now: Date,
  ): Promise<boolean>;
  abstract revokeDevice(deviceId: string, userId: string, now: Date): Promise<boolean>;
}
