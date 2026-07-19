import type { Server } from 'node:http';
import { ValidationPipe, type INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { HttpExceptionFilter } from '../src/common/filters/http-exception.filter';

Object.assign(process.env, {
  NODE_ENV: 'test',
  DATABASE_URL: 'postgresql://test:test@localhost:5432/hepet_test',
  REDIS_URL: 'redis://localhost:6379',
  JWT_ACCESS_SECRET: 'test-access-secret-with-at-least-32-characters',
  JWT_REFRESH_SECRET: 'test-refresh-secret-with-at-least-32-characters',
  SMS_CODE_SECRET: 'test-sms-secret-with-at-least-32-characters',
  INVITATION_TOKEN_SECRET: 'test-invitation-secret-with-at-least-32-characters',
  PUSH_TOKEN_SECRET: 'test-push-token-secret-with-at-least-32-characters',
  PUSH_TOKEN_ENCRYPTION_KEY: '0'.repeat(64),
  INTERNAL_ADMIN_SECRET: 'test-internal-admin-secret-with-at-least-32-characters',
  RATE_LIMIT_SECRET: 'test-rate-limit-secret-with-at-least-32-characters',
});

describe('API application', () => {
  let app: INestApplication | undefined;

  function getApp(): INestApplication {
    if (!app) {
      throw new Error('Test application has not been initialized');
    }
    return app;
  }

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useGlobalFilters(new HttpExceptionFilter());
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
    );
    await app.init();
  });

  afterAll(async () => {
    await app?.close();
  });

  it('serves the versioned health endpoint with a request id', async () => {
    const response = await request(getApp().getHttpServer() as Server)
      .get('/v1/health')
      .expect(200);

    expect(response.headers['x-request-id']).toEqual(expect.any(String));
    expect(response.body as unknown).toMatchObject({ status: 'ok', service: 'api' });
  });

  it('returns the standard error envelope for missing routes', async () => {
    const response = await request(getApp().getHttpServer() as Server)
      .get('/v1/missing')
      .expect(404);
    const body = response.body as unknown as {
      error: { code: string; message: string; requestId: string };
    };

    expect(body.error.code).toBe('HTTP_404');
    expect(body.error.message).toBe('Cannot GET /v1/missing');
    expect(body.error.requestId).toEqual(expect.any(String));
  });
});
