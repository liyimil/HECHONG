import { createCipheriv, randomBytes } from 'node:crypto';
import { PrismaService } from '@hepet/database';
import { decryptPushToken, JPushProvider } from './jpush.provider';

const key = '0'.repeat(64);

function encrypt(value: string): string {
  const iv = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', Buffer.from(key, 'hex'), iv);
  const encrypted = Buffer.concat([cipher.update(value, 'utf8'), cipher.final()]);
  return `v1:${iv.toString('base64url')}:${cipher.getAuthTag().toString('base64url')}:${encrypted.toString('base64url')}`;
}

describe('JPushProvider', () => {
  it('decrypts a registration only at delivery time and does not put it in message logs', async () => {
    const registration = 'jpush-registration-id-123';
    const encrypted = encrypt(registration);
    expect(decryptPushToken(key, encrypted)).toBe(registration);
    const prisma = {
      device: { findMany: jest.fn().mockResolvedValue([{ pushTokenEncrypted: encrypted }]) },
    } as unknown as PrismaService;
    const fetchMock = jest
      .spyOn(global, 'fetch')
      .mockResolvedValue(new Response(JSON.stringify({ msg_id: '88' }), { status: 200 }));

    await expect(
      new JPushProvider(prisma, 'app-key', 'master-secret', key, 'https://push.test').send({
        recipientUserId: '11111111-1111-4111-8111-111111111111',
        deviceIds: ['22222222-2222-4222-8222-222222222222'],
        title: '宠物照护提醒',
        body: '请打开和宠查看最新状态。',
        data: {
          householdId: '44444444-4444-4444-8444-444444444444',
          notificationId: '55555555-5555-4555-8555-555555555555',
          taskId: '33333333-3333-4333-8333-333333333333',
          taskVersion: '2',
          requiresConfirmation: false,
        },
      }),
    ).resolves.toEqual({ providerMessageId: '88' });
    const body = (fetchMock.mock.calls[0]?.[1] as RequestInit).body;
    expect(typeof body).toBe('string');
    const requestBody = body as string;
    expect(requestBody).toContain(registration);
    expect(requestBody).not.toContain(encrypted);
    const payload = JSON.parse(requestBody) as {
      notification: {
        android: { custom_buttons: Array<{ name: string; action: string }> };
        ios: { category: string };
      };
    };
    expect(payload.notification.android.custom_buttons).toHaveLength(2);
    expect(payload.notification.android.custom_buttons[0]?.action).toContain('action=complete');
    expect(payload.notification.ios.category).toBe('HEPET_CARE_TASK');
    fetchMock.mockRestore();
  });
});
