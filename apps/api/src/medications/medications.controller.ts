import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { CreateMedicationDto } from './dto/create-medication.dto';
import { CreateMedicationVersionDto } from './dto/create-medication-version.dto';
import { MedicationsService } from './medications.service';

@ApiTags('medications')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/medications')
export class MedicationsController {
  constructor(private readonly medicationsService: MedicationsService) {}

  @Get()
  @ApiOperation({ summary: 'List medication definitions and immutable versions for one pet' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Query('petId', ParseUUIDPipe) petId: string,
  ) {
    return this.medicationsService.list(auth.userId, householdId, petId);
  }

  @Post()
  @ApiOperation({ summary: 'Create medication and its first immutable dose version' })
  create(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: CreateMedicationDto,
  ) {
    return this.medicationsService.create(auth.userId, householdId, body);
  }

  @Post(':medicationId/versions')
  @ApiOperation({ summary: 'Append a dose version without changing historical task snapshots' })
  createVersion(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('medicationId', ParseUUIDPipe) medicationId: string,
    @Body() body: CreateMedicationVersionDto,
  ) {
    return this.medicationsService.createVersion(auth.userId, householdId, medicationId, body);
  }
}
