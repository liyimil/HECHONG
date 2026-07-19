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
import { RevokeMemberDto } from './dto/revoke-member.dto';
import { UpdateMemberRoleDto } from './dto/update-member-role.dto';
import { MembersService } from './members.service';

@ApiTags('members')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/members')
export class MembersController {
  constructor(private readonly membersService: MembersService) {}

  @Get()
  @ApiOperation({ summary: 'List active household members' })
  list(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
  ) {
    return this.membersService.list(auth.userId, householdId);
  }

  @Patch(':memberUserId/role')
  @ApiOperation({ summary: 'Change a member role with optimistic concurrency' })
  updateRole(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('memberUserId', ParseUUIDPipe) memberUserId: string,
    @Body() body: UpdateMemberRoleDto,
  ) {
    return this.membersService.updateRole(auth.userId, householdId, memberUserId, body);
  }

  @Post(':memberUserId/revoke')
  @ApiOperation({ summary: 'Revoke household access immediately' })
  revoke(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Param('memberUserId', ParseUUIDPipe) memberUserId: string,
    @Body() body: RevokeMemberDto,
  ) {
    return this.membersService.revoke(auth.userId, householdId, memberUserId, body);
  }
}
