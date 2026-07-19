import { parseEnvironment } from './environment';

const validEnvironment = {
  NODE_ENV: 'test',
  API_HOST: '127.0.0.1',
  API_PORT: '3001',
  DATABASE_URL: 'postgresql://user:pass@localhost:5432/hepet',
  REDIS_URL: 'redis://localhost:6379',
  JWT_ACCESS_SECRET: 'a'.repeat(32),
  JWT_REFRESH_SECRET: 'b'.repeat(32),
  SMS_CODE_SECRET: 'c'.repeat(32),
  INVITATION_TOKEN_SECRET: 'd'.repeat(32),
  PUSH_TOKEN_SECRET: 'e'.repeat(32),
  PUSH_TOKEN_ENCRYPTION_KEY: 'f'.repeat(64),
  INTERNAL_ADMIN_SECRET: 'test-internal-admin-secret-with-at-least-32-characters',
  RATE_LIMIT_SECRET: 'test-rate-limit-secret-with-at-least-32-characters',
  LOG_LEVEL: 'error',
};

describe('parseEnvironment', () => {
  it('parses valid environment variables', () => {
    expect(parseEnvironment(validEnvironment)).toMatchObject({
      NODE_ENV: 'test',
      API_PORT: 3001,
    });
  });

  it('rejects short secrets', () => {
    expect(() => parseEnvironment({ ...validEnvironment, JWT_ACCESS_SECRET: 'too-short' })).toThrow(
      'JWT_ACCESS_SECRET',
    );
  });

  it('rejects partially configured external login providers', () => {
    expect(() => parseEnvironment({ ...validEnvironment, WECHAT_APP_ID: 'wx-only' })).toThrow(
      'WECHAT_APP_SECRET',
    );
    expect(() =>
      parseEnvironment({ ...validEnvironment, APPLE_SIGN_IN_CLIENT_ID: 'com.example.hepet' }),
    ).toThrow('Sign in with Apple');
  });
});
