import { Body, Controller, Headers, Param, ParseEnumPipe, Put } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { SetFeatureFlagDto } from './dto/set-feature-flag.dto';
import { FeatureFlagsService, featureFlagKeys, type FeatureFlagKey } from './feature-flags.service';

@ApiTags('internal-feature-flags')
@Controller('internal/feature-flags')
export class FeatureFlagsController {
  constructor(private readonly featureFlags: FeatureFlagsService) {}

  @Put(':key')
  @ApiOperation({ summary: 'Set an audited environment, household or user feature override' })
  set(
    @Headers('x-internal-admin-secret') secret: string | undefined,
    @Param('key', new ParseEnumPipe(Object.fromEntries(featureFlagKeys.map((key) => [key, key]))))
    key: FeatureFlagKey,
    @Body() body: SetFeatureFlagDto,
  ) {
    return this.featureFlags.set(secret, key, body);
  }
}
