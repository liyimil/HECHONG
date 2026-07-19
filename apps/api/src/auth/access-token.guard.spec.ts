import { UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AccessTokenGuard } from './access-token.guard';
import { AuthRepository } from './auth.repository';

describe('AccessTokenGuard token verification', () => {
  const secret = 'test-access-secret-with-at-least-32-characters';
  const userId = '11111111-1111-4111-8111-111111111111';
  const deviceId = '22222222-2222-4222-8222-222222222222';

  it('verifies the configured signing secret and the active device binding', async () => {
    const jwt = new JwtService();
    const token = await jwt.signAsync(
      { sub: userId, deviceId, type: 'access' },
      { secret, expiresIn: '15m' },
    );
    const repository = {
      findActiveDevice: jest.fn().mockResolvedValue({ id: deviceId, userId }),
    } as unknown as AuthRepository;
    const guard = new AccessTokenGuard(jwt, repository, {
      accessTokenSecret: secret,
      smsCodeSecret: 'sms-code-secret-with-at-least-32-characters',
      oauthIdentitySecret: 'oauth-identity-secret-with-at-least-32-characters',
      oauthTokenEncryptionKey: 'd'.repeat(64),
    });

    await expect(guard.authenticateToken(token)).resolves.toMatchObject({
      userId,
      deviceId,
      authenticatedAt: expect.any(Date),
    });
  });

  it('rejects a token signed with a different secret', async () => {
    const jwt = new JwtService();
    const token = await jwt.signAsync(
      { sub: userId, deviceId, type: 'access' },
      { secret: 'different-secret-with-at-least-32-characters', expiresIn: '15m' },
    );
    const repository = {
      findActiveDevice: jest.fn(),
    } as unknown as AuthRepository;
    const guard = new AccessTokenGuard(jwt, repository, {
      accessTokenSecret: secret,
      smsCodeSecret: 'sms-code-secret-with-at-least-32-characters',
      oauthIdentitySecret: 'oauth-identity-secret-with-at-least-32-characters',
      oauthTokenEncryptionKey: 'd'.repeat(64),
    });

    await expect(guard.authenticateToken(token)).rejects.toBeInstanceOf(UnauthorizedException);
  });
});
