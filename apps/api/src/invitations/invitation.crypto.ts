import { createHmac, randomBytes, randomInt } from 'node:crypto';

export function generateInvitationToken(): string {
  return randomBytes(32).toString('base64url');
}

export function generateFamilyCode(): string {
  return randomInt(0, 1_000_000).toString().padStart(6, '0');
}

export function invitationDigest(secret: string, value: string): string {
  return createHmac('sha256', secret).update(value).digest('hex');
}
