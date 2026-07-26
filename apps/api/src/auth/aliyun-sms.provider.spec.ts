import { AliyunSmsProvider, type AliyunSmsConfig } from './aliyun-sms.provider';

const testConfig: AliyunSmsConfig = {
  accessKeyId: 'test-access-key-id',
  accessKeySecret: 'test-access-key-secret',
  signName: '和宠',
  templateCode: 'SMS_123456789',
};

describe('AliyunSmsProvider', () => {
  let originalFetch: typeof globalThis.fetch;

  beforeEach(() => {
    originalFetch = globalThis.fetch;
  });

  afterEach(() => {
    globalThis.fetch = originalFetch;
  });

  function mockFetch(responseBody: Record<string, unknown>, status = 200) {
    globalThis.fetch = jest.fn().mockResolvedValue({
      ok: status >= 200 && status < 300,
      status,
      statusText: status === 200 ? 'OK' : 'Error',
      json: () => Promise.resolve(responseBody),
    });
  }

  it('calls the Aliyun SendSms API with correct parameters', async () => {
    mockFetch({ Code: 'OK', RequestId: 'req-001' });
    const provider = new AliyunSmsProvider(testConfig);

    await provider.sendVerificationCode('+8613800138000', '123456', 300);

    expect(globalThis.fetch).toHaveBeenCalledTimes(1);
    const callUrl = (globalThis.fetch as jest.Mock).mock.calls[0][0] as string;

    expect(callUrl).toMatch(/^https:\/\/dysmsapi\.aliyuncs\.com\/\?/);
    expect(callUrl).toContain('Action=SendSms');
    expect(callUrl).toContain('Version=2017-05-25');
    expect(callUrl).toContain('AccessKeyId=test-access-key-id');
    expect(callUrl).toContain('SignName=');
    expect(callUrl).toContain('TemplateCode=SMS_123456789');
    expect(callUrl).toContain('PhoneNumbers=');
    expect(callUrl).toContain('Signature=');
    expect(callUrl).toContain('SignatureMethod=HMAC-SHA1');
    expect(callUrl).toContain('SignatureVersion=1.0');
  });

  it('includes the code and minutes in TemplateParam', async () => {
    mockFetch({ Code: 'OK', RequestId: 'req-002' });
    const provider = new AliyunSmsProvider(testConfig);

    await provider.sendVerificationCode('+8613800138000', '654321', 300);

    const callUrl = (globalThis.fetch as jest.Mock).mock.calls[0][0] as string;
    const params = new URLSearchParams(callUrl.split('?')[1]);
    const templateParam = JSON.parse(decodeURIComponent(params.get('TemplateParam')!));

    expect(templateParam).toEqual({ code: '654321', minutes: 5 });
  });

  it('uses a custom endpoint when configured', async () => {
    mockFetch({ Code: 'OK', RequestId: 'req-003' });
    const provider = new AliyunSmsProvider({
      ...testConfig,
      endpoint: 'dysmsapi.cn-hangzhou.aliyuncs.com',
    });

    await provider.sendVerificationCode('+8613800138000', '111111', 300);

    const callUrl = (globalThis.fetch as jest.Mock).mock.calls[0][0] as string;
    expect(callUrl).toMatch(/^https:\/\/dysmsapi\.cn-hangzhou\.aliyuncs\.com\/\?/);
  });

  it('throws on API-level error response', async () => {
    mockFetch({
      Code: 'isv.BUSINESS_LIMIT_CONTROL',
      Message: 'trigger frequency limit',
      RequestId: 'req-err',
    });
    const provider = new AliyunSmsProvider(testConfig);

    await expect(provider.sendVerificationCode('+8613800138000', '123456', 300)).rejects.toThrow(
      'Aliyun SMS error: isv.BUSINESS_LIMIT_CONTROL',
    );
  });

  it('throws on HTTP error status', async () => {
    mockFetch({ Code: 'InternalError', Message: 'server error', RequestId: 'req-500' }, 500);
    const provider = new AliyunSmsProvider(testConfig);

    await expect(provider.sendVerificationCode('+8613800138000', '123456', 300)).rejects.toThrow(
      'Aliyun SMS error',
    );
  });

  it('produces a deterministic signature for fixed inputs', () => {
    const provider = new AliyunSmsProvider(testConfig);

    // Access the private method via bracket notation for testing
    const params: Record<string, string> = {
      AccessKeyId: 'testid',
      Action: 'SendSms',
      Format: 'JSON',
      PhoneNumbers: '+8613800138000',
      SignName: '和宠',
      SignatureMethod: 'HMAC-SHA1',
      SignatureNonce: 'fixed-nonce',
      SignatureVersion: '1.0',
      TemplateCode: 'SMS_001',
      TemplateParam: '{"code":"123456","minutes":5}',
      Timestamp: '2026-07-22T00:00:00Z',
      Version: '2017-05-25',
    };

    const sig = (
      provider as unknown as { computeSignature: (p: Record<string, string>) => string }
    ).computeSignature(params);

    // Signature should be a non-empty base64 string
    expect(sig).toMatch(/^[A-Za-z0-9+/]+=*$/);
    expect(sig.length).toBeGreaterThan(10);

    // Same input should always produce the same signature
    const sig2 = (
      provider as unknown as { computeSignature: (p: Record<string, string>) => string }
    ).computeSignature(params);
    expect(sig2).toBe(sig);
  });
});
