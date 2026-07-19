import { createCipheriv, createHmac, randomBytes } from 'node:crypto';

export function pushTokenDigest(secret: string, registrationId: string): string {
  return createHmac('sha256', secret).update(registrationId).digest('hex');
}

export function encryptPushToken(keyHex: string, registrationId: string): string {
  const key = Buffer.from(keyHex, 'hex');
  if (key.length !== 32) throw new Error('Push token encryption key must be 32 bytes');
  const initializationVector = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', key, initializationVector);
  const ciphertext = Buffer.concat([cipher.update(registrationId, 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return [
    'v1',
    initializationVector.toString('base64url'),
    tag.toString('base64url'),
    ciphertext.toString('base64url'),
  ].join(':');
}
