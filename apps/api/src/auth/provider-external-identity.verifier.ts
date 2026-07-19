import {
  createPrivateKey,
  createPublicKey,
  createSign,
  createVerify,
  randomUUID,
  type JsonWebKey as CryptoJsonWebKey,
} from 'node:crypto';
import {
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { OAUTH_CONFIG, type OAuthConfig } from './auth.constants';
import { ExternalIdentityVerifier } from './external-identity.verifier';
import type { OAuthAvailability, VerifiedExternalIdentity } from './auth.types';

interface AppleClaims {
  iss?: string;
  aud?: string | string[];
  exp?: number;
  sub?: string;
  nonce?: string;
}

interface AppleJwk extends CryptoJsonWebKey {
  kid?: string;
  alg?: string;
}

@Injectable()
export class ProviderExternalIdentityVerifier extends ExternalIdentityVerifier {
  private appleKeys: { expiresAt: number; keys: AppleJwk[] } | undefined;

  constructor(@Inject(OAUTH_CONFIG) private readonly config: OAuthConfig) {
    super();
  }

  availability(): OAuthAvailability {
    return {
      wechat: Boolean(this.config.wechatAppId && this.config.wechatAppSecret),
      apple: Boolean(
        this.config.appleClientId &&
        this.config.appleTeamId &&
        this.config.appleKeyId &&
        this.config.applePrivateKeyBase64,
      ),
    };
  }

  async verifyWechat(code: string): Promise<VerifiedExternalIdentity> {
    if (!this.config.wechatAppId || !this.config.wechatAppSecret) {
      throw new ServiceUnavailableException('WeChat login is not configured');
    }
    const url = new URL('https://api.weixin.qq.com/sns/oauth2/access_token');
    url.search = new URLSearchParams({
      appid: this.config.wechatAppId,
      secret: this.config.wechatAppSecret,
      code,
      grant_type: 'authorization_code',
    }).toString();
    const response = await this.request(url, { signal: AbortSignal.timeout(8_000) }, 'WeChat');
    const body = (await response.json()) as {
      errcode?: number;
      errmsg?: string;
      access_token?: string;
      openid?: string;
      unionid?: string;
    };
    if (!response.ok || body.errcode || !body.access_token || !body.openid) {
      throw new UnauthorizedException('WeChat authorization code is invalid or expired');
    }
    const validation = new URL('https://api.weixin.qq.com/sns/auth');
    validation.search = new URLSearchParams({
      access_token: body.access_token,
      openid: body.openid,
    }).toString();
    const validationResponse = await this.request(
      validation,
      { signal: AbortSignal.timeout(8_000) },
      'WeChat',
    );
    const validationBody = (await validationResponse.json()) as { errcode?: number };
    if (!validationResponse.ok || validationBody.errcode !== 0) {
      throw new UnauthorizedException('WeChat credential validation failed');
    }
    return {
      provider: 'WECHAT',
      // OpenID is stable for this registered mobile app on both supported platforms.
      // UnionID is optional and can appear only after Open Platform account linking,
      // so switching between the two would risk creating a second local account.
      subject: `openid:${body.openid}`,
    };
  }

  async verifyApple(input: {
    identityToken: string;
    authorizationCode: string;
    expectedNonce: string;
  }): Promise<VerifiedExternalIdentity> {
    const clientId = this.config.appleClientId;
    if (
      !clientId ||
      !this.config.appleTeamId ||
      !this.config.appleKeyId ||
      !this.config.applePrivateKeyBase64
    ) {
      throw new ServiceUnavailableException('Sign in with Apple is not configured');
    }
    const clientClaims = await this.verifyAppleIdentityToken(
      input.identityToken,
      clientId,
      input.expectedNonce,
    );
    const tokenResponse = await this.request(
      'https://appleid.apple.com/auth/token',
      {
        method: 'POST',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          client_id: clientId,
          client_secret: this.createAppleClientSecret(),
          code: input.authorizationCode,
          grant_type: 'authorization_code',
        }),
        signal: AbortSignal.timeout(8_000),
      },
      'Apple',
    );
    const tokenBody = (await tokenResponse.json()) as {
      id_token?: string;
      refresh_token?: string;
      error?: string;
    };
    if (!tokenResponse.ok || !tokenBody.id_token || !tokenBody.refresh_token) {
      throw new UnauthorizedException('Apple authorization code is invalid or expired');
    }
    const exchangedClaims = await this.verifyAppleIdentityToken(
      tokenBody.id_token,
      clientId,
      input.expectedNonce,
    );
    if (clientClaims.sub !== exchangedClaims.sub) {
      throw new UnauthorizedException('Apple token subject mismatch');
    }
    return {
      provider: 'APPLE',
      subject: clientClaims.sub,
      providerRefreshToken: tokenBody.refresh_token,
    };
  }

  private async verifyAppleIdentityToken(
    token: string,
    clientId: string,
    expectedNonce: string,
  ): Promise<Required<Pick<AppleClaims, 'sub'>>> {
    const [encodedHeader, encodedPayload, encodedSignature] = token.split('.');
    if (!encodedHeader || !encodedPayload || !encodedSignature) {
      throw new UnauthorizedException('Apple identity token is malformed');
    }
    let header: { kid?: string; alg?: string };
    let claims: AppleClaims;
    try {
      header = JSON.parse(
        Buffer.from(encodedHeader, 'base64url').toString('utf8'),
      ) as typeof header;
      claims = JSON.parse(Buffer.from(encodedPayload, 'base64url').toString('utf8')) as AppleClaims;
    } catch {
      throw new UnauthorizedException('Apple identity token is malformed');
    }
    if (!header.kid || header.alg !== 'RS256') {
      throw new UnauthorizedException('Apple identity token algorithm is not accepted');
    }
    let keys = await this.getAppleKeys();
    let jwk = keys.find((key) => key.kid === header.kid && key.alg === 'RS256');
    if (!jwk) {
      keys = await this.getAppleKeys(true);
      jwk = keys.find((key) => key.kid === header.kid && key.alg === 'RS256');
    }
    if (!jwk) throw new UnauthorizedException('Apple signing key is unknown');
    const verifier = createVerify('RSA-SHA256');
    verifier.update(`${encodedHeader}.${encodedPayload}`);
    verifier.end();
    if (
      !verifier.verify(
        createPublicKey({ key: jwk, format: 'jwk' }),
        Buffer.from(encodedSignature, 'base64url'),
      )
    ) {
      throw new UnauthorizedException('Apple identity token signature is invalid');
    }
    const now = Math.floor(Date.now() / 1000);
    const audienceMatches = Array.isArray(claims.aud)
      ? claims.aud.includes(clientId)
      : claims.aud === clientId;
    if (
      claims.iss !== 'https://appleid.apple.com' ||
      !audienceMatches ||
      !claims.exp ||
      claims.exp <= now ||
      !claims.sub ||
      claims.nonce !== expectedNonce
    ) {
      throw new UnauthorizedException('Apple identity token claims are invalid');
    }
    return { sub: claims.sub };
  }

  private async getAppleKeys(forceRefresh = false): Promise<AppleJwk[]> {
    if (!forceRefresh && this.appleKeys && this.appleKeys.expiresAt > Date.now()) {
      return this.appleKeys.keys;
    }
    const response = await this.request(
      'https://appleid.apple.com/auth/keys',
      { signal: AbortSignal.timeout(8_000) },
      'Apple',
    );
    if (!response.ok) throw new ServiceUnavailableException('Apple signing keys are unavailable');
    const body = (await response.json()) as { keys?: AppleJwk[] };
    if (!body.keys?.length) throw new ServiceUnavailableException('Apple signing keys are empty');
    this.appleKeys = { keys: body.keys, expiresAt: Date.now() + 60 * 60 * 1000 };
    return body.keys;
  }

  private createAppleClientSecret(): string {
    const now = Math.floor(Date.now() / 1000);
    const header = this.base64url({ alg: 'ES256', kid: this.config.appleKeyId, typ: 'JWT' });
    const payload = this.base64url({
      iss: this.config.appleTeamId,
      iat: now,
      exp: now + 300,
      aud: 'https://appleid.apple.com',
      sub: this.config.appleClientId,
      jti: randomUUID(),
    });
    const signer = createSign('SHA256');
    signer.update(`${header}.${payload}`);
    signer.end();
    const privateKey = createPrivateKey({
      key: Buffer.from(this.config.applePrivateKeyBase64!, 'base64').toString('utf8'),
      format: 'pem',
    });
    const signature = signer.sign({ key: privateKey, dsaEncoding: 'ieee-p1363' });
    return `${header}.${payload}.${signature.toString('base64url')}`;
  }

  private base64url(value: object): string {
    return Buffer.from(JSON.stringify(value)).toString('base64url');
  }

  private async request(
    input: string | URL,
    init: RequestInit,
    provider: 'Apple' | 'WeChat',
  ): Promise<Response> {
    try {
      return await fetch(input, init);
    } catch {
      throw new ServiceUnavailableException(`${provider} identity service is unavailable`);
    }
  }
}
