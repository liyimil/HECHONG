import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { DevicesService } from './devices.service';
import { RegisterPushDeviceDto } from './dto/register-push-device.dto';
import { UnregisterPushDeviceDto } from './dto/unregister-push-device.dto';

@ApiTags('devices')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('devices/current/push')
export class DevicesController {
  constructor(private readonly devicesService: DevicesService) {}

  @Post('register')
  @ApiOperation({ summary: 'Register or rotate the current device push identifier' })
  register(@CurrentAuthContext() auth: CurrentAuth, @Body() body: RegisterPushDeviceDto) {
    return this.devicesService.register(auth.userId, auth.deviceId, body);
  }

  @Post('unregister')
  @ApiOperation({ summary: 'Remove push delivery capability from the current device' })
  unregister(@CurrentAuthContext() auth: CurrentAuth, @Body() body: UnregisterPushDeviceDto) {
    return this.devicesService.unregister(auth.userId, auth.deviceId, body.requestId);
  }
}
