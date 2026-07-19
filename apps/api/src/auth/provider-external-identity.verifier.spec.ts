import { createSign, generateKeyPairSync, type KeyObject } from 'node:crypto';
import { UnauthorizedException } from '@nestjs/common';
import type { OAuthConfig } from './auth.constants';
import { ProviderExternalIdentityVerifier } from './provider-external-identity.verifier';

function base64url(value: object): string {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

describe('ProviderExternalIdentityVerifier', () => {
  afterEach(() => jest.restoreAllMocks());

  it('uses the app-scoped OpenID consistently and validates the exchanged access token', async () => {
    const fetchMock = jest
      .spyOn(global, 'fetch')
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({ access_token: 'access', openid: 'openid-1', unionid: 'unionid-1' }),
          { status: 200 },
        ),
      )
      .mockResolvedValueOnce(new Response(JSON.stringify({ errcode: 0 }), { status: 200 }));
    const verifier = new ProviderExternalIdentityVerifier({
      wechatAppId: 'wx-app-id',
      wechatAppSecret: 'server-only-secret',
    });

    await expect(verifier.verifyWechat('single-use-code')).resolves.toMatchObject({
      provider: 'WECHAT',
      subject: 'openid:openid-1',
    });
    expect(fetchMock).toHaveBeenCalledTimes(2);
    const exchangeUrl = fetchMock.mock.calls[0]?.[0];
    expect(exchangeUrl).toBeInstanceOf(URL);
    expect((exchangeUrl as URL).searchParams.get('code')).toBe('single-use-code');
  });

  it('verifies Apple signature, claims, nonce, code exchange and stable subject', async () => {
    const { privateKey: appleSigningKey, publicKey: applePublicKey } = generateKeyPairSync('rsa', {
      modulusLength: 2048,
    });
    const { privateKey: developerKey } = generateKeyPairSync('ec', {
      namedCurve: 'prime256v1',
    });
    const nonce = 'expected-nonce-sha256';
    const clientId = 'com.example.hepet';
    const token = signAppleToken(appleSigningKey, {
      iss: 'https://appleid.apple.com',
      aud: clientId,
      exp: Math.floor(Date.now() / 1000) + 300,
      sub: 'stable-apple-user-id',
      nonce,
    });
    const publicJwk = applePublicKey.export({ format: 'jwk' });
    jest
      .spyOn(global, 'fetch')
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({ keys: [{ ...publicJwk, kid: 'apple-key-1', alg: 'RS256' }] }),
          { status: 200 },
        ),
      )
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ id_token: token, refresh_token: 'provider-refresh-token' }), {
          status: 200,
        }),
      );
    const config: OAuthConfig = {
      appleClientId: clientId,
      appleTeamId: 'TEAM123456',
      appleKeyId: 'DEVKEY1234',
      applePrivateKeyBase64: Buffer.from(
        developerKey.export({ format: 'pem', type: 'pkcs8' }),
      ).toString('base64'),
    };
    const verifier = new ProviderExternalIdentityVerifier(config);

    await expect(
      verifier.verifyApple({
        identityToken: token,
        authorizationCode: 'single-use-code',
        expectedNonce: nonce,
      }),
    ).resolves.toEqual({
      provider: 'APPLE',
      subject: 'stable-apple-user-id',
      providerRefreshToken: 'provider-refresh-token',
    });
  });

  it('rejects a correctly signed Apple token when the nonce differs', async () => {
    const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
    const token = signAppleToken(privateKey, {
      iss: 'https://appleid.apple.com',
      aud: 'com.example.hepet',
      exp: Math.floor(Date.now() / 1000) + 300,
      sub: 'stable-apple-user-id',
      nonce: 'wrong-nonce',
    });
    const publicJwk = publicKey.export({ format: 'jwk' });
    jest
      .spyOn(global, 'fetch')
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({ keys: [{ ...publicJwk, kid: 'apple-key-1', alg: 'RS256' }] }),
          { status: 200 },
        ),
      );
    const { privateKey: developerKey } = generateKeyPairSync('ec', {
      namedCurve: 'prime256v1',
    });
    const verifier = new ProviderExternalIdentityVerifier({
      appleClientId: 'com.example.hepet',
      appleTeamId: 'TEAM123456',
      appleKeyId: 'DEVKEY1234',
      applePrivateKeyBase64: Buffer.from(
        developerKey.export({ format: 'pem', type: 'pkcs8' }),
      ).toString('base64'),
    });

    await expect(
      verifier.verifyApple({
        identityToken: token,
        authorizationCode: 'single-use-code',
        expectedNonce: 'expected-nonce',
      }),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });
});

function signAppleToken(privateKey: KeyObject, claims: object): string {
  const header = base64url({ alg: 'RS256', kid: 'apple-key-1', typ: 'JWT' });
  const payload = base64url(claims);
  const signer = createSign('RSA-SHA256');
  signer.update(`${header}.${payload}`);
  signer.end();
  return `${header}.${payload}.${signer.sign(privateKey).toString('base64url')}`;
}
