export interface SmsProvider {
  sendVerificationCode(phone: string, code: string, expiresInSeconds: number): Promise<void>;
}
