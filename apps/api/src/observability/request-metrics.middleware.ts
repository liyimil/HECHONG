import { Injectable, type NestMiddleware } from '@nestjs/common';
import type { NextFunction, Request, Response } from 'express';
import { MetricsService } from './metrics.service';

@Injectable()
export class RequestMetricsMiddleware implements NestMiddleware {
  constructor(private readonly metrics: MetricsService) {}

  use(request: Request, response: Response, next: NextFunction): void {
    const startedAt = process.hrtime.bigint();
    response.once('finish', () => {
      if (response.locals.completionDuplicateBlocked === true) {
        this.metrics.duplicateBlocks.inc();
      }
      const durationSeconds = Number(process.hrtime.bigint() - startedAt) / 1_000_000_000;
      this.metrics.httpDuration.observe(
        {
          method: request.method,
          route: this.normalizedPath(request.path),
          status: String(response.statusCode),
        },
        durationSeconds,
      );
    });
    next();
  }

  private normalizedPath(path: string): string {
    return path
      .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}/gi, ':id')
      .replace(/\/\d+(?=\/|$)/g, '/:number')
      .slice(0, 160);
  }
}
