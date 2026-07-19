import { encryptPushToken, pushTokenDigest } from './push-token.crypto';

describe('push token protection', () => {
  it('uses a stable keyed digest and randomized authenticated encryption', () => {
    const registrationId = 'jpush-registration-id-123456';
    const secret = 'push-token-secret-with-at-least-32-characters';
    const key = 'a'.repeat(64);

    expect(pushTokenDigest(secret, registrationId)).toBe(pushTokenDigest(secret, registrationId));
    const first = encryptPushToken(key, registrationId);
    const second = encryptPushToken(key, registrationId);
    expect(first).not.toBe(second);
    expect(first).not.toContain(registrationId);
    expect(first.startsWith('v1:')).toBe(true);
  });
});
