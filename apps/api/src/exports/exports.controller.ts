import { Controller, Get, Param, ParseUUIDPipe, Res, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProduces, ApiTags } from '@nestjs/swagger';
import type { Response } from 'express';
import { AccessTokenGuard } from '../auth/access-token.guard';
import { CurrentAuthContext, type CurrentAuth } from '../auth/current-auth.decorator';
import { ExportsService } from './exports.service';

@ApiTags('exports')
@ApiBearerAuth()
@UseGuards(AccessTokenGuard)
@Controller('households/:householdId/exports')
export class ExportsController {
  constructor(private readonly exportsService: ExportsService) {}

  @Get('care-data.csv')
  @ApiProduces('text/csv')
  @ApiOperation({ summary: 'Download an authenticated complete CSV export without a public link' })
  async csv(
    @CurrentAuthContext() auth: CurrentAuth,
    @Param('householdId', ParseUUIDPipe) householdId: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<string> {
    const csv = await this.exportsService.csv(auth.userId, householdId);
    response.type('text/csv; charset=utf-8');
    response.setHeader('Content-Disposition', 'attachment; filename="hepet-care-data.csv"');
    response.setHeader('Cache-Control', 'private, no-store');
    return `\uFEFF${csv}`;
  }
}
