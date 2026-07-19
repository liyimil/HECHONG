import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { DevicesController } from './devices.controller';
import { DevicesService } from './devices.service';
import { DeviceManagementController } from './device-management.controller';

@Module({
  imports: [AuthModule],
  controllers: [DevicesController, DeviceManagementController],
  providers: [DevicesService],
})
export class DevicesModule {}
