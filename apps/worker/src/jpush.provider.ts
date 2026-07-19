import { createDecipheriv } from 'node:crypto';
import { PrismaService } from '@hepet/database';
import { PushProvider, type PushMessage } from './push.provider';

interface JPushResponse {
  msg_id?: string | number;
}

export class JPushProvider extends PushProvider {
  constructor(
    private readonly prisma: PrismaService,
    private readonly appKey: string,
    private readonly masterSecret: string,
    private readonly encryptionKeyHex: string,
    private readonly endpoint = 'https://api.jpush.cn/v3/push',
  ) {
    super();
  }

  async send(message: PushMessage): Promise<{ providerMessageId: string }> {
    const devices = await this.prisma.device.findMany({
      where: {
        id: { in: message.deviceIds },
        revokedAt: null,
        pushProvider: 'JPUSH',
        pushTokenEncrypted: { not: null },
      },
      select: { pushTokenEncrypted: true },
    });
    const registrationIds = devices.flatMap((device) =>
      device.pushTokenEncrypted
        ? [decryptPushToken(this.encryptionKeyHex, device.pushTokenEncrypted)]
        : [],
    );
    if (registrationIds.length === 0) throw new Error('No active JPush registrations');
    const notificationActionUrl = (action: 'complete' | 'snooze') => {
      const parameters = new URLSearchParams({ action });
      for (const key of [
        'householdId',
        'notificationId',
        'taskId',
        'taskVersion',
        'requiresConfirmation',
      ]) {
        const value = message.data[key];
        if (value !== undefined) parameters.set(key, String(value));
      }
      return `hepet://app/notification-action?${parameters.toString()}`;
    };
    const hasTaskAction =
      typeof message.data.notificationId === 'string' &&
      typeof message.data.taskId === 'string' &&
      typeof message.data.taskVersion === 'string';
    const response = await fetch(this.endpoint, {
      method: 'POST',
      headers: {
        authorization: `Basic ${Buffer.from(`${this.appKey}:${this.masterSecret}`).toString('base64')}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        platform: 'all',
        audience: { registration_id: registrationIds },
        notification: {
          alert: message.body,
          android: {
            alert: message.body,
            title: message.title,
            extras: message.data,
            intent: { url: 'hepet://app/today' },
            ...(hasTaskAction
              ? {
                  custom_buttons: [
                    {
                      name: message.data.requiresConfirmation ? '打开确认' : '已完成',
                      action_type: 2,
                      action: notificationActionUrl('complete'),
                      data: 'complete',
                    },
                    {
                      name: '稍后提醒',
                      action_type: 2,
                      action: notificationActionUrl('snooze'),
                      data: 'snooze',
                    },
                  ],
                }
              : {}),
          },
          ios: {
            alert: { title: message.title, body: message.body },
            sound: 'default',
            ...(hasTaskAction
              ? {
                  category: message.data.requiresConfirmation
                    ? 'HEPET_HIGH_RISK_TASK'
                    : 'HEPET_CARE_TASK',
                }
              : {}),
            extras: message.data,
          },
        },
        message: {
          title: message.title,
          msg_content: message.body,
          content_type: 'application/json',
          extras: message.data,
        },
        options: {
          apns_production: process.env.NODE_ENV === 'production',
          time_to_live: 86_400,
        },
      }),
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Error(`JPush responded with HTTP ${response.status}`);
    const result = (await response.json()) as JPushResponse;
    if (result.msg_id === undefined) throw new Error('JPush response did not include a message id');
    return { providerMessageId: String(result.msg_id) };
  }
}

export function decryptPushToken(keyHex: string, encrypted: string): string {
  const [version, ivEncoded, tagEncoded, ciphertextEncoded] = encrypted.split(':');
  if (version !== 'v1' || !ivEncoded || !tagEncoded || !ciphertextEncoded) {
    throw new Error('Encrypted push token format is invalid');
  }
  const key = Buffer.from(keyHex, 'hex');
  if (key.length !== 32) throw new Error('Push token encryption key must be 32 bytes');
  const decipher = createDecipheriv('aes-256-gcm', key, Buffer.from(ivEncoded, 'base64url'));
  decipher.setAuthTag(Buffer.from(tagEncoded, 'base64url'));
  return Buffer.concat([
    decipher.update(Buffer.from(ciphertextEncoded, 'base64url')),
    decipher.final(),
  ]).toString('utf8');
}
