import { randomUUID } from 'node:crypto';
import { Logger } from '@nestjs/common';
import { PushProvider, type PushMessage } from './push.provider';

export class DevelopmentPushProvider extends PushProvider {
  private readonly logger = new Logger(DevelopmentPushProvider.name);

  send(message: PushMessage): Promise<{ providerMessageId: string }> {
    this.logger.debug(
      `Mock push for ${message.recipientUserId} (${message.deviceIds.length} device(s))`,
    );
    return Promise.resolve({ providerMessageId: `mock:${randomUUID()}` });
  }
}

export class UnconfiguredPushProvider extends PushProvider {
  send(message: PushMessage): Promise<{ providerMessageId: string }> {
    void message;
    return Promise.reject(new Error('Production push provider is not configured'));
  }
}
