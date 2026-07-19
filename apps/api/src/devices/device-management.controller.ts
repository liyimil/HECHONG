import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { DevicesService } from './devices.service';
import { RevokeDeviceDto } from './dto/revoke-device.dto';

@ApiTags('devices')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('devices')
export class DeviceManagementController {
  constructor(private readonly devicesService: DevicesService) {}

  @Get()
  @ApiOperation({ summary: 'List login devices without exposing token material' })
  list(@CurrentAuthContext() auth: CurrentAuth) {
    return this.devicesService.list(auth.userId, auth.deviceId);
  }

  @Post(':deviceId/revoke')
  @ApiOperation({ summary: 'Revoke another device and its refresh token immediately' })
  revoke(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('deviceId', ParseUUIDPipe) deviceId: string,
    @Body() body: RevokeDeviceDto,
  ) {
    return this.devicesService.revokeOther(auth.userId, auth.deviceId, deviceId, body.requestId);
  }
}
