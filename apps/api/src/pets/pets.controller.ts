import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { CreatePetDto } from './dto/create-pet.dto';
import { UpdatePetDto } from './dto/update-pet.dto';
import { DeletePetDto } from './dto/delete-pet.dto';
import { PetsService } from './pets.service';

@ApiTags('pets')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/pets')
export class PetsController {
  constructor(private readonly petsService: PetsService) {}

  @Post()
  @ApiOperation({ summary: 'Add a pet to a managed household' })
  create(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: CreatePetDto,
  ) {
    return this.petsService.create(auth.userId, householdId, body);
  }

  @Get()
  @ApiOperation({ summary: 'List pets visible in a household' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.petsService.list(auth.userId, householdId);
  }

  @Patch(':petId')
  @ApiOperation({ summary: 'Update a pet using optimistic concurrency' })
  update(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('petId', ParseUUIDPipe) petId: string,
    @Body() body: UpdatePetDto,
  ) {
    return this.petsService.update(auth.userId, householdId, petId, body);
  }

  @Post(':petId/delete')
  @ApiOperation({ summary: 'Soft-delete a pet while preserving all care history and audit data' })
  delete(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('petId', ParseUUIDPipe) petId: string,
    @Body() body: DeletePetDto,
  ) {
    return this.petsService.delete(auth.userId, householdId, petId, body);
  }
}
