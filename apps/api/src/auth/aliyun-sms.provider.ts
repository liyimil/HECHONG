import { createHmac, randomUUID } from 'node:crypto';
import { Logger } from '@nestjs/common';
import type { SmsProvider } from './sms.provider';

export interface AliyunSmsConfig {
  accessKeyId: string;
  accessKeySecret: string;
  signName: string;
  templateCode: string;
  /** Default: 'dysmsapi.aliyuncs.com' */
  endpoint?: string;
}

interface AliyunSmsResponseBody {
  Code?: string;
  Message?: string;
  RequestId?: string;
}

/**
 * Production SMS provider backed by Alibaba Cloud Short Message Service.
 *
 * Uses the native `fetch` API (Node 24) to call the Dysmsapi 2017-05-25
 * RPC endpoint — no extra SDK dependency required.
 */
export class AliyunSmsProvider implements SmsProvider {
  private readonly logger = new Logger(AliyunSmsProvider.name);
  private readonly endpoint: string;

  constructor(private readonly config: AliyunSmsConfig) {
    this.endpoint = config.endpoint ?? 'dysmsapi.aliyuncs.com';
  }

  async sendVerificationCode(phone: string, code: string, expiresInSeconds: number): Promise<void> {
    const templateParam = JSON.stringify({ code, minutes: Math.ceil(expiresInSeconds / 60) });

    const commonParams: Record<string, string> = {
      AccessKeyId: this.config.accessKeyId,
      SignatureMethod: 'HMAC-SHA1',
      SignatureVersion: '1.0',
      SignatureNonce: cryptoRandom(),
      Format: 'JSON',
      Action: 'SendSms',
      Version: '2017-05-25',
      Timestamp: new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'),
      PhoneNumbers: phone,
      SignName: this.config.signName,
      TemplateCode: this.config.templateCode,
      TemplateParam: templateParam,
    };

    const signature = this.computeSignature(commonParams);
    commonParams.Signature = signature;

    const url = `https://${this.endpoint}/?${buildQueryString(commonParams)}`;

    const response = await fetch(url, { method: 'GET' });
    const body = (await response.json()) as AliyunSmsResponseBody;

    if (!response.ok || body.Code !== 'OK') {
      const requestId = body.RequestId ?? 'unknown';
      const errorCode = body.Code ?? `HTTP_${response.status}`;
      const errorMessage = body.Message ?? response.statusText;
      this.logger.error(
        `Aliyun SMS failed: ${errorCode} — ${errorMessage} (RequestId: ${requestId})`,
      );
      throw new Error(`Aliyun SMS error: ${errorCode} — ${errorMessage}`);
    }

    this.logger.log(`SMS sent to ${phone}, RequestId: ${body.RequestId}`);
  }

  /**
   * Compute the RPC signature for the given parameters.
   * Reference: https://help.aliyun.com/document_detail/25492.html
   */
  private computeSignature(params: Record<string, string>): string {
    const sortedKeys = Object.keys(params).sort();
    const canonicalized = sortedKeys
      .map((key) => `${percentEncode(key)}=${percentEncode(params[key] as string)}`)
      .join('&');

    const stringToSign = `GET&${percentEncode('/')}&${percentEncode(canonicalized)}`;

    return createHmac('sha1', `${this.config.accessKeySecret}&`)
      .update(stringToSign)
      .digest('base64');
  }
}

function percentEncode(value: string): string {
  return encodeURIComponent(value)
    .replace(/!/g, '%21')
    .replace(/'/g, '%27')
    .replace(/\(/g, '%28')
    .replace(/\)/g, '%29')
    .replace(/\*/g, '%2A');
}

function buildQueryString(params: Record<string, string>): string {
  return Object.entries(params)
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&');
}

/** Generate a nonce string from Node's built-in crypto randomUUID. */
function cryptoRandom(): string {
  return randomUUID();
}
