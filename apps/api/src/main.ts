import 'reflect-metadata';
import 'dotenv/config';
import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import type { NextFunction, Request, Response } from 'express';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { HttpExceptionFilter } from './common/filters/http-exception.filter';
import { parseEnvironment } from './config/environment';

async function bootstrap(): Promise<void> {
  const environment = parseEnvironment();
  const app = await NestFactory.create(AppModule, {
    abortOnError: true,
  });
  const express = app.getHttpAdapter().getInstance() as {
    set(name: string, value: unknown): void;
  };
  express.set('trust proxy', environment.TRUST_PROXY_HOPS);

  app.use(
    helmet({
      contentSecurityPolicy: false,
      strictTransportSecurity:
        environment.NODE_ENV === 'production'
          ? { maxAge: 31_536_000, includeSubDomains: true, preload: true }
          : false,
    }),
  );
  if (environment.NODE_ENV === 'production') {
    app.use((request: Request, response: Response, next: NextFunction) => {
      if (request.secure || request.header('x-forwarded-proto') === 'https') return next();
      response.status(426).json({
        error: { code: 'HTTPS_REQUIRED', message: 'HTTPS is required' },
      });
    });
  }
  const allowedOrigins = environment.ALLOWED_ORIGINS.split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
  app.enableCors({
    origin: allowedOrigins.length > 0 ? allowedOrigins : false,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    allowedHeaders: ['authorization', 'content-type', 'x-request-id'],
    maxAge: 600,
  });

  app.setGlobalPrefix('v1');
  app.useGlobalFilters(new HttpExceptionFilter());
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.enableShutdownHooks();

  if (environment.NODE_ENV !== 'production') {
    const config = new DocumentBuilder()
      .setTitle('和宠 API')
      .setDescription('家庭宠物协作管家MVP API')
      .setVersion('1.0')
      .build();
    const document = SwaggerModule.createDocument(app, config);
    SwaggerModule.setup('docs', app, document, { jsonDocumentUrl: 'openapi.json' });
  }

  await app.listen(environment.API_PORT, environment.API_HOST);
}

void bootstrap();
