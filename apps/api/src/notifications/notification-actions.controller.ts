import { Body, Controller, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { SnoozeNotificationDto } from './dto/snooze-notification.dto';
import { NotificationsService } from './notifications.service';

@ApiTags('notifications')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('notifications')
export class NotificationActionsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  @Post(':notificationId/snooze')
  @ApiOperation({ summary: 'Create one deduplicated follow-up reminder' })
  snooze(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('notificationId', ParseUUIDPipe) notificationId: string,
    @Body() body: SnoozeNotificationDto,
  ) {
    return this.notificationsService.snooze(auth.userId, notificationId, body);
  }
}
