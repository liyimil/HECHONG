export const CURRENT_PRIVACY_CONSENT_VERSION = '2026-07-18-v1';
export const SMS_CODE_TTL_SECONDS = 300;
export const SMS_MAX_ATTEMPTS = 5;
export const AUTH_SECURITY_CONFIG = Symbol('AUTH_SECURITY_CONFIG');
export const SMS_PROVIDER = Symbol('SMS_PROVIDER');
export const EXTERNAL_IDENTITY_VERIFIER = Symbol('EXTERNAL_IDENTITY_VERIFIER');
export const OAUTH_CONFIG = Symbol('OAUTH_CONFIG');

export interface AuthSecurityConfig {
  accessTokenSecret: string;
  smsCodeSecret: string;
  oauthIdentitySecret: string;
  oauthTokenEncryptionKey: string;
}

export interface OAuthConfig {
  wechatAppId?: string;
  wechatAppSecret?: string;
  appleClientId?: string;
  appleTeamId?: string;
  appleKeyId?: string;
  applePrivateKeyBase64?: string;
}
