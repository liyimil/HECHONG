import type { Request } from 'express';
import {
  CanActivate,
  ExecutionContext,
  Inject,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AUTH_SECURITY_CONFIG, type AuthSecurityConfig } from './auth.constants';
import { AuthRepository } from './auth.repository';
import type { AccessTokenPayload } from './auth.types';

export interface AuthenticatedRequest extends Request {
  auth: { userId: string; deviceId: string; authenticatedAt: Date };
}

@Injectable()
export class AccessTokenGuard implements CanActivate {
  constructor(
    private readonly jwtService: JwtService,
    private readonly repository: AuthRepository,
    @Inject(AUTH_SECURITY_CONFIG) private readonly security: AuthSecurityConfig,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const authorization = request.header('authorization');
    const token = authorization?.startsWith('Bearer ') ? authorization.slice(7).trim() : null;

    if (!token) {
      throw new UnauthorizedException('请先登录');
    }

    request.auth = await this.authenticateToken(token);
    return true;
  }

  async authenticateToken(
    token: string,
  ): Promise<{ userId: string; deviceId: string; authenticatedAt: Date }> {
    let payload: AccessTokenPayload;
    try {
      payload = await this.jwtService.verifyAsync<AccessTokenPayload>(token, {
        secret: this.security.accessTokenSecret,
      });
    } catch {
      throw new UnauthorizedException('登录状态已失效，请重新登录');
    }

    if (payload.type !== 'access' || !payload.sub || !payload.deviceId) {
      throw new UnauthorizedException('登录状态已失效，请重新登录');
    }

    const device = await this.repository.findActiveDevice(payload.deviceId);
    if (!device || device.userId !== payload.sub) {
      throw new UnauthorizedException('登录状态已失效，请重新登录');
    }

    return {
      userId: payload.sub,
      deviceId: payload.deviceId,
      authenticatedAt: new Date((payload.iat ?? 0) * 1000),
    };
  }
}
