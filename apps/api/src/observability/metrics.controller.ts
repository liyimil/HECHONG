import { Controller, Get, Headers, Res } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import type { Response } from 'express';
import { MetricsService } from './metrics.service';

@ApiExcludeController()
@Controller('internal/metrics')
export class MetricsController {
  constructor(private readonly metrics: MetricsService) {}

  @Get()
  async get(
    @Headers('x-internal-admin-secret') secret: string | undefined,
    @Res() response: Response,
  ): Promise<void> {
    this.metrics.assertCredential(secret);
    response.type(this.metrics.registry.contentType).send(await this.metrics.render());
  }
}
