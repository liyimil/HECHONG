import { createParamDecorator, type ExecutionContext } from '@nestjs/common';
import type { AuthenticatedRequest } from './access-token.guard';

export interface CurrentAuth {
  userId: string;
  deviceId: string;
  authenticatedAt: Date;
}

export const CurrentAuthContext = createParamDecorator(
  (_data: unknown, context: ExecutionContext): CurrentAuth => {
    return context.switchToHttp().getRequest<AuthenticatedRequest>().auth;
  },
);
