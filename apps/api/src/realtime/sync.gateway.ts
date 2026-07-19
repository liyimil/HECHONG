import { Logger } from '@nestjs/common';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
  WsException,
} from '@nestjs/websockets';
import { MembershipStatus, PrismaService } from '@hepet/database';
import type { Server, Socket } from 'socket.io';
import { AccessTokenGuard } from '../auth/access-token.guard';

interface SocketIdentity {
  userId: string;
  deviceId: string;
}

@WebSocketGateway({ namespace: '/sync', transports: ['websocket', 'polling'] })
export class SyncGateway implements OnGatewayConnection {
  private readonly logger = new Logger(SyncGateway.name);

  @WebSocketServer()
  private server!: Server;

  constructor(
    private readonly accessTokens: AccessTokenGuard,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket): Promise<void> {
    const authToken = client.handshake.auth.token as unknown;
    const authorization = client.handshake.headers.authorization;
    const token =
      typeof authToken === 'string'
        ? authToken
        : authorization?.startsWith('Bearer ')
          ? authorization.slice(7).trim()
          : null;
    if (!token) {
      client.disconnect(true);
      return;
    }
    try {
      const data = client.data as { identity?: SocketIdentity };
      data.identity = await this.accessTokens.authenticateToken(token);
    } catch {
      this.logger.warn(`Rejected realtime connection ${client.id}`);
      client.disconnect(true);
    }
  }

  @SubscribeMessage('subscribe_household')
  async subscribe(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { householdId?: string },
  ): Promise<{ householdId: string; cursor: string }> {
    const identity = (client.data as { identity?: SocketIdentity }).identity;
    if (!identity || !body.householdId) throw new WsException('Invalid subscription');
    const membership = await this.prisma.membership.findFirst({
      where: {
        userId: identity.userId,
        householdId: body.householdId,
        status: MembershipStatus.ACTIVE,
      },
      select: { household: { select: { changeSeq: true } } },
    });
    if (!membership) throw new WsException('Household is not visible');
    await client.join(this.room(body.householdId));
    return { householdId: body.householdId, cursor: membership.household.changeSeq.toString() };
  }

  emitHouseholdChanged(householdId: string, cursor: string): void {
    this.server.to(this.room(householdId)).emit('household_changed', { householdId, cursor });
  }

  async revokeUser(householdId: string, userId: string): Promise<void> {
    const sockets = await this.server.in(this.room(householdId)).fetchSockets();
    for (const socket of sockets) {
      const identity = (socket.data as { identity?: SocketIdentity }).identity;
      if (identity?.userId === userId) {
        socket.leave(this.room(householdId));
        socket.emit('household_access_revoked', { householdId });
      }
    }
  }

  private room(householdId: string): string {
    return `household:${householdId}`;
  }
}
