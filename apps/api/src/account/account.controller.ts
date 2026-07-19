import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { AccountService } from './account.service';
import { RequestAccountDeletionDto } from './dto/request-account-deletion.dto';
import { WithdrawPrivacyConsentDto } from './dto/withdraw-privacy-consent.dto';

@ApiTags('account')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('account')
export class AccountController {
  constructor(private readonly accountService: AccountService) {}

  @Post('deletion')
  @ApiOperation({ summary: 'Request deletion of only the authenticated user account' })
  delete(@CurrentAuthContext() auth: CurrentAuth, @Body() body: RequestAccountDeletionDto) {
    return this.accountService.requestDeletion(auth, body);
  }

  @Post('privacy-consent/withdraw')
  @ApiOperation({ summary: 'Withdraw the current privacy consent and stop third-party push use' })
  withdrawPrivacyConsent(
    @CurrentAuthContext() auth: CurrentAuth,
    @Body() body: WithdrawPrivacyConsentDto,
  ) {
    return this.accountService.withdrawPrivacyConsent(auth.userId, body);
  }
}
