import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { CreateHouseholdDto } from './dto/create-household.dto';
import { DeleteHouseholdDto } from './dto/delete-household.dto';
import { HouseholdsService } from './households.service';

@ApiTags('households')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households')
export class HouseholdsController {
  constructor(private readonly householdsService: HouseholdsService) {}

  @Post()
  @ApiOperation({ summary: 'Create a household for the current user' })
  create(@CurrentAuthContext() auth: CurrentAuth, @Body() body: CreateHouseholdDto) {
    return this.householdsService.create(auth.userId, body.name);
  }

  @Get()
  @ApiOperation({ summary: 'List households visible to the current user' })
  list(@CurrentAuthContext() auth: CurrentAuth) {
    return this.householdsService.listForUser(auth.userId);
  }

  @Get(':householdId')
  @ApiOperation({ summary: 'Get one visible household' })
  get(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.householdsService.getForUser(auth.userId, householdId);
  }

  @Post(':householdId/delete')
  @ApiOperation({ summary: 'Request creator-only household deletion after export acknowledgement' })
  delete(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: DeleteHouseholdDto,
  ) {
    return this.householdsService.delete(auth.userId, householdId, body);
  }
}
