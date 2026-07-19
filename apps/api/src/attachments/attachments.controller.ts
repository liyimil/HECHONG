import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { AttachmentsService } from './attachments.service';
import { CreateUploadIntentDto } from './dto/create-upload-intent.dto';

@ApiTags('attachments')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/attachments')
export class AttachmentsController {
  constructor(private readonly attachments: AttachmentsService) {}

  @Post('upload-intents')
  @ApiOperation({ summary: 'Create a constrained private-object upload form' })
  create(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: CreateUploadIntentDto,
  ) {
    return this.attachments.createUploadIntent(auth.userId, householdId, body);
  }

  @Post(':attachmentId/complete')
  @ApiOperation({ summary: 'Verify object metadata and mark a private attachment ready' })
  complete(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('attachmentId', ParseUUIDPipe) attachmentId: string,
  ) {
    return this.attachments.complete(auth.userId, householdId, attachmentId);
  }

  @Get(':attachmentId/download')
  @ApiOperation({ summary: 'Create a five-minute private download URL' })
  download(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('attachmentId', ParseUUIDPipe) attachmentId: string,
  ) {
    return this.attachments.download(auth.userId, householdId, attachmentId);
  }
}
