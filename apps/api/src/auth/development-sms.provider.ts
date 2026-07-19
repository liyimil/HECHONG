import { Logger } from '@nestjs/common';
import type { SmsProvider } from './sms.provider';

export class DevelopmentSmsProvider implements SmsProvider {
  private readonly logger = new Logger(DevelopmentSmsProvider.name);

  sendVerificationCode(phone: string, code: string, expiresInSeconds: number): Promise<void> {
    this.logger.warn(
      `Development SMS for ${phone}: code=${code}, expiresIn=${expiresInSeconds}s. Never enable this provider in production.`,
    );
    return Promise.resolve();
  }
}

export class UnconfiguredSmsProvider implements SmsProvider {
  sendVerificationCode(): Promise<void> {
    return Promise.reject(new Error('Production SMS provider is not configured'));
  }
}
