import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { AcceptInvitationDto } from './dto/accept-invitation.dto';
import { CreateInvitationDto } from './dto/create-invitation.dto';
import { PreviewInvitationDto } from './dto/preview-invitation.dto';
import { RevokeInvitationDto } from './dto/revoke-invitation.dto';
import { InvitationsService } from './invitations.service';
import { RateLimitService } from '../security/rate-limit.service';

@ApiTags('invitations')
@Controller()
export class InvitationsController {
  constructor(
    private readonly invitationsService: InvitationsService,
    private readonly rateLimits: RateLimitService,
  ) {}

  @Get('households/:householdId/invitations')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'List active invitations for household managers' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.invitationsService.list(auth.userId, householdId);
  }

  @Post('households/:householdId/invitations')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Create a time-limited high-entropy invitation and six-digit code' })
  create(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Body() body: CreateInvitationDto,
  ) {
    return this.invitationsService.create(auth.userId, householdId, body);
  }

  @Post('households/:householdId/invitations/:invitationId/revoke')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Revoke an invitation immediately' })
  revoke(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('invitationId', ParseUUIDPipe) invitationId: string,
    @Body() body: RevokeInvitationDto,
  ) {
    return this.invitationsService.revoke(auth.userId, householdId, invitationId, body.requestId);
  }

  @Get('invitations/preview')
  @ApiOperation({ summary: 'Preview only the non-sensitive household invitation context' })
  async preview(@Req() request: Request, @Query() query: PreviewInvitationDto) {
    await this.rateLimits.consume(`invitation-preview:${request.ip}`, 20, 900);
    return this.invitationsService.preview(query);
  }

  @Post('invitations/accept')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Join a household with a valid invitation' })
  async accept(
    @CurrentAuthContext() auth: CurrentAuth,
    @Req() request: Request,
    @Body() body: AcceptInvitationDto,
  ) {
    await this.rateLimits.consume(`invitation-accept:${auth.userId}:${request.ip}`, 10, 900);
    return this.invitationsService.accept(auth.userId, body);
  }
}
