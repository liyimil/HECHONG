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
import { CarePlansService } from './care-plans.service';
import { CreateCarePlanDto } from './dto/create-care-plan.dto';
import { UpdateCarePlanDto } from './dto/update-care-plan.dto';

@ApiTags('care-plans')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/care-plans')
export class CarePlansController {
  constructor(private readonly carePlansService: CarePlansService) {}

  @Post()
  @ApiOperation({ summary: 'Create a daily fixed care plan and its next fourteen tasks' })
  create(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: CreateCarePlanDto,
  ) {
    return this.carePlansService.create(auth.userId, householdId, body);
  }

  @Get()
  @ApiOperation({ summary: 'List care plans visible in a household' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.carePlansService.list(auth.userId, householdId);
  }

  @Patch(':planId')
  @ApiOperation({ summary: 'Modify, pause or resume a plan without rewriting task history' })
  update(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('planId', ParseUUIDPipe) planId: string,
    @Body() body: UpdateCarePlanDto,
  ) {
    return this.carePlansService.update(auth.userId, householdId, planId, body);
  }
}
