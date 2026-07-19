import type { OAuthAvailability, VerifiedExternalIdentity } from './auth.types';

export abstract class ExternalIdentityVerifier {
  abstract availability(): OAuthAvailability;
  abstract verifyWechat(code: string): Promise<VerifiedExternalIdentity>;
  abstract verifyApple(input: {
    identityToken: string;
    authorizationCode: string;
    expectedNonce: string;
  }): Promise<VerifiedExternalIdentity>;
}
