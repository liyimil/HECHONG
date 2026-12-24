import { createHmac } from 'node:crypto';

// Reproduce a lost create response without storing either bearer credential.
export function invitationCredentials(secret: string, nonce: string) {
  const token = createHmac('sha256', secret)
    .update('invite-token:' + nonce)
    .digest('base64url');
  const number = createHmac('sha256', secret)
    .update('family-code:' + nonce)
    .digest()
    .readUIntBE(0, 6);
  return { token, code: String(number % 1_000_000).padStart(6, '0') };
}

export function invitationDigest(secret: string, value: string): string {
  return createHmac('sha256', secret).update(value).digest('hex');
}
