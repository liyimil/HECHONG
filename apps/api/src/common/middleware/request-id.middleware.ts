import { randomUUID } from 'node:crypto';
import type { NextFunction, Request, Response } from 'express';
import { Injectable, type NestMiddleware } from '@nestjs/common';

const requestIdHeader = 'x-request-id';

@Injectable()
export class RequestIdMiddleware implements NestMiddleware {
  use(request: Request, response: Response, next: NextFunction): void {
    const incoming = request.header(requestIdHeader)?.trim();
    const requestId = incoming && incoming.length <= 128 ? incoming : randomUUID();

    response.setHeader(requestIdHeader, requestId);
    response.locals.requestId = requestId;
    next();
  }
}
