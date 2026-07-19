export interface VerificationChallengeData {
  id: string;
  phoneHash: string;
  codeHash: string;
  consentVersion: string;
  attempts: number;
  expiresAt: Date;
  consumedAt: Date | null;
  createdAt: Date;
}

export interface DeviceSessionData {
  id: string;
  userId: string;
  refreshTokenHash: string | null;
  revokedAt: Date | null;
}

export interface AuthSessionIdentity {
  userId: string;
  deviceId: string;
}

export interface AuthTokens extends AuthSessionIdentity {
  accessToken: string;
  refreshToken: string;
}

export interface AccessTokenPayload {
  sub: string;
  deviceId: string;
  type: 'access';
  iat?: number;
}

export type ExternalProvider = 'WECHAT' | 'APPLE';

export interface VerifiedExternalIdentity {
  provider: ExternalProvider;
  subject: string;
  providerRefreshToken?: string;
}

export interface OAuthAvailability {
  wechat: boolean;
  apple: boolean;
}
