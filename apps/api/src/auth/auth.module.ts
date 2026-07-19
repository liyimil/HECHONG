import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import {
  AUTH_SECURITY_CONFIG,
  EXTERNAL_IDENTITY_VERIFIER,
  OAUTH_CONFIG,
  SMS_PROVIDER,
  type AuthSecurityConfig,
  type OAuthConfig,
} from './auth.constants';
import { AccessTokenGuard } from './access-token.guard';
import { AuthController } from './auth.controller';
import { AuthRepository } from './auth.repository';
import { AuthService } from './auth.service';
import { DevelopmentSmsProvider, UnconfiguredSmsProvider } from './development-sms.provider';
import { PrismaAuthRepository } from './prisma-auth.repository';
import { parseEnvironment } from '../config/environment';
import { ProviderExternalIdentityVerifier } from './provider-external-identity.verifier';

@Module({
  imports: [JwtModule.register({})],
  controllers: [AuthController],
  providers: [
    AuthService,
    AccessTokenGuard,
    { provide: AuthRepository, useClass: PrismaAuthRepository },
    {
      provide: AUTH_SECURITY_CONFIG,
      useFactory: (): AuthSecurityConfig => {
        const environment = parseEnvironment();
        return {
          accessTokenSecret: environment.JWT_ACCESS_SECRET,
          smsCodeSecret: environment.SMS_CODE_SECRET,
          oauthIdentitySecret: environment.OAUTH_IDENTITY_SECRET ?? environment.SMS_CODE_SECRET,
          oauthTokenEncryptionKey:
            environment.OAUTH_TOKEN_ENCRYPTION_KEY ?? environment.PUSH_TOKEN_ENCRYPTION_KEY,
        };
      },
    },
    {
      provide: OAUTH_CONFIG,
      useFactory: (): OAuthConfig => {
        const environment = parseEnvironment();
        return {
          ...(environment.WECHAT_APP_ID ? { wechatAppId: environment.WECHAT_APP_ID } : {}),
          ...(environment.WECHAT_APP_SECRET
            ? { wechatAppSecret: environment.WECHAT_APP_SECRET }
            : {}),
          ...(environment.APPLE_SIGN_IN_CLIENT_ID
            ? { appleClientId: environment.APPLE_SIGN_IN_CLIENT_ID }
            : {}),
          ...(environment.APPLE_SIGN_IN_TEAM_ID
            ? { appleTeamId: environment.APPLE_SIGN_IN_TEAM_ID }
            : {}),
          ...(environment.APPLE_SIGN_IN_KEY_ID
            ? { appleKeyId: environment.APPLE_SIGN_IN_KEY_ID }
            : {}),
          ...(environment.APPLE_SIGN_IN_PRIVATE_KEY_BASE64
            ? { applePrivateKeyBase64: environment.APPLE_SIGN_IN_PRIVATE_KEY_BASE64 }
            : {}),
        };
      },
    },
    ProviderExternalIdentityVerifier,
    {
      provide: EXTERNAL_IDENTITY_VERIFIER,
      useExisting: ProviderExternalIdentityVerifier,
    },
    {
      provide: SMS_PROVIDER,
      useFactory: () => {
        return process.env.NODE_ENV === 'production'
          ? new UnconfiguredSmsProvider()
          : new DevelopmentSmsProvider();
      },
    },
  ],
  exports: [AuthService, AccessTokenGuard, AuthRepository, JwtModule, AUTH_SECURITY_CONFIG],
})
export class AuthModule {}
