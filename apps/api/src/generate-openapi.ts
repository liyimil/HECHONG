import 'reflect-metadata';
import 'dotenv/config';
import { writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';

async function generate(): Promise<void> {
  const app = await NestFactory.create(AppModule, { logger: false, abortOnError: false });
  app.setGlobalPrefix('v1');
  const config = new DocumentBuilder()
    .setTitle('和宠 API')
    .setDescription('家庭宠物协作管家MVP API')
    .setVersion('1.0')
    .build();
  const document = SwaggerModule.createDocument(app, config);
  const target = resolve(process.cwd(), '../../docs/openapi.json');
  await writeFile(target, `${JSON.stringify(document, null, 2)}\n`, 'utf8');
  await app.close();
}

void generate().catch((error: unknown) => {
  console.error(
    'OpenAPI generation failed',
    error instanceof Error ? error.message : 'Unknown error',
  );
  process.exitCode = 1;
});
