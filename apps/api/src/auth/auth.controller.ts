import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseEnumPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessTokenGuard } from './access-token.guard';
import { AuthService } from './auth.service';
import { CurrentAuthContext, type CurrentAuth } from './current-auth.decorator';
import { RefreshSessionDto } from './dto/refresh-session.dto';
import { RequestSmsCodeDto } from './dto/request-sms-code.dto';
import { VerifySmsCodeDto } from './dto/verify-sms-code.dto';
import { RateLimitService } from '../security/rate-limit.service';
import { AppleOAuthDto } from './dto/apple-oauth.dto';
import { BindAppleDto } from './dto/bind-apple.dto';
import { BindWechatDto } from './dto/bind-wechat.dto';
import { WechatOAuthDto } from './dto/wechat-oauth.dto';

enum LoginIdentityProviderParam {
  WECHAT = 'WECHAT',
  APPLE = 'APPLE',
}

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(
    private readonly authService: AuthService,
    private readonly rateLimits: RateLimitService,
  ) {}

  @Get('oauth/config')
  @ApiOperation({ summary: 'Return login providers configured for this deployment' })
  oauthConfig() {
    return this.authService.oauthAvailability();
  }

  @Post('oauth/apple/nonce')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Issue a short-lived, single-use nonce for Sign in with Apple' })
  async createAppleNonce(@Req() request: Request) {
    await this.rateLimits.consume(`apple-nonce:${request.ip}`, 10, 60);
    return this.authService.createAppleNonce();
  }

  @Post('oauth/wechat')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Validate a WeChat code on the server and create a device session' })
  async wechat(@Req() request: Request, @Body() body: WechatOAuthDto) {
    await this.rateLimits.consume(`wechat-login:${request.ip}`, 10, 60);
    return this.authService.loginWithWechat(body);
  }

  @Post('oauth/apple')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Validate Apple code, signed identity token and nonce on the server' })
  async apple(@Req() request: Request, @Body() body: AppleOAuthDto) {
    await this.rateLimits.consume(`apple-login:${request.ip}`, 10, 60);
    return this.authService.loginWithApple(body);
  }

  @Post('identities/wechat')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Bind a freshly verified WeChat identity to the current account' })
  async bindWechat(@CurrentAuthContext() auth: CurrentAuth, @Body() body: BindWechatDto) {
    await this.rateLimits.consume(`wechat-bind:${auth.userId}`, 10, 3600);
    return this.authService.bindWechat(auth.userId, body.code);
  }

  @Get('identities')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'List external login methods bound to the current account' })
  identities(@CurrentAuthContext() auth: CurrentAuth) {
    return this.authService.listExternalIdentities(auth.userId);
  }

  @Post('identities/apple')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Bind a freshly verified Apple identity to the current account' })
  async bindApple(@CurrentAuthContext() auth: CurrentAuth, @Body() body: BindAppleDto) {
    await this.rateLimits.consume(`apple-bind:${auth.userId}`, 10, 3600);
    return this.authService.bindApple(auth.userId, body);
  }

  @Delete('identities/:provider')
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Unlink a login identity without removing the last login method' })
  unlinkIdentity(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('provider', new ParseEnumPipe(LoginIdentityProviderParam))
    provider: LoginIdentityProviderParam,
  ) {
    return this.authService.unlinkExternalIdentity(auth.userId, provider);
  }

  @Post('sms/request')
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({ summary: 'Request a one-time SMS verification code' })
  async requestSmsCode(@Req() request: Request, @Body() body: RequestSmsCodeDto) {
    await this.rateLimits.consume(`sms-request:${request.ip}`, 5, 60);
    return this.authService.requestSmsCode(body.phone, body.consentVersion);
  }

  @Post('sms/verify')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Verify an SMS code and create a device session' })
  async verifySmsCode(@Req() request: Request, @Body() body: VerifySmsCodeDto) {
    await this.rateLimits.consume(`sms-verify:${request.ip}:${body.challengeId}`, 8, 900);
    return this.authService.verifySmsCode(body);
  }

  @Post('refresh')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Rotate a refresh token and issue a new access token' })
  refresh(@Body() body: RefreshSessionDto) {
    return this.authService.refreshSession(body.deviceId, body.refreshToken);
  }

  @Post('logout')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiBearerAuth()
  @UseGuards(AccessTokenGuard)
  @ApiOperation({ summary: 'Revoke the current device session' })
  async logout(@CurrentAuthContext() auth: CurrentAuth): Promise<void> {
    await this.authService.revokeSession(auth.deviceId, auth.userId);
  }
}
