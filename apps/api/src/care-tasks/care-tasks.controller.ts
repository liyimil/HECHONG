import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { CareTasksService } from './care-tasks.service';
import { CompleteCareTaskDto } from './dto/complete-care-task.dto';
import { ListCareTasksDto } from './dto/list-care-tasks.dto';
import { SkipCareTaskDto } from './dto/skip-care-task.dto';
import { UpdateCareTaskDto } from './dto/update-care-task.dto';
import { CreateExtraExecutionDto } from './dto/create-extra-execution.dto';

@ApiTags('care-tasks')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/care-tasks')
export class CareTasksController {
  constructor(private readonly careTasksService: CareTasksService) {}

  @Get()
  @ApiOperation({ summary: 'List task instances in a household time range' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Query() query: ListCareTasksDto,
  ) {
    return this.careTasksService.list(auth.userId, householdId, query);
  }

  @Post(':taskId/complete')
  @ApiOperation({ summary: 'Atomically complete a task with an idempotency key' })
  complete(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('taskId', ParseUUIDPipe) taskId: string,
    @Body() body: CompleteCareTaskDto,
  ) {
    return this.careTasksService.complete(auth.userId, householdId, taskId, body);
  }

  @Post(':taskId/skip')
  @ApiOperation({ summary: 'Skip a task with an auditable reason' })
  skip(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('taskId', ParseUUIDPipe) taskId: string,
    @Body() body: SkipCareTaskDto,
  ) {
    return this.careTasksService.skip(auth.userId, householdId, taskId, body);
  }

  @Patch(':taskId')
  @ApiOperation({ summary: 'Override or cancel one task without changing its plan' })
  update(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('taskId', ParseUUIDPipe) taskId: string,
    @Body() body: UpdateCareTaskDto,
  ) {
    return this.careTasksService.update(auth.userId, householdId, taskId, body);
  }

  @Post(':taskId/extra-executions')
  @ApiOperation({
    summary: 'Append a confirmed extra execution without replacing the primary fact',
  })
  extraExecution(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('taskId', ParseUUIDPipe) taskId: string,
    @Body() body: CreateExtraExecutionDto,
  ) {
    return this.careTasksService.createExtraExecution(auth.userId, householdId, taskId, body);
  }

  @Get(':taskId/audit')
  @ApiOperation({ summary: 'Read the ordered completion, revocation, correction and extra chain' })
  audit(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('taskId', ParseUUIDPipe) taskId: string,
  ) {
    return this.careTasksService.audit(auth.userId, householdId, taskId);
  }
}
