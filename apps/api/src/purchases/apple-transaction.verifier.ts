import { readFileSync } from 'node:fs';
import { Injectable, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import {
  Environment,
  SignedDataVerifier,
  type JWSTransactionDecodedPayload,
} from '@apple/app-store-server-library';
import { parseEnvironment } from '../config/environment';

export abstract class AppleTransactionVerifier {
  abstract verify(signedTransaction: string): Promise<JWSTransactionDecodedPayload>;
}

@Injectable()
export class OfficialAppleTransactionVerifier extends AppleTransactionVerifier {
  private readonly environment = parseEnvironment();
  private production?: SignedDataVerifier;
  private sandbox?: SignedDataVerifier;

  async verify(signedTransaction: string): Promise<JWSTransactionDecodedPayload> {
    this.initialize();
    try {
      return await this.production!.verifyAndDecodeTransaction(signedTransaction);
    } catch (productionError) {
      if (this.environment.APPLE_ALLOW_SANDBOX === 'true') {
        try {
          return await this.sandbox!.verifyAndDecodeTransaction(signedTransaction);
        } catch {
          // Return one stable public error without exposing certificate or JWS details.
        }
      }
      throw new UnauthorizedException({
        code: 'APPLE_TRANSACTION_INVALID',
        message: 'The App Store transaction could not be verified',
        cause: productionError instanceof Error ? productionError.name : 'VerificationError',
      });
    }
  }

  private initialize(): void {
    if (this.production) return;
    const { APPLE_BUNDLE_ID, APPLE_APP_ID, APPLE_ROOT_CA_PATHS } = this.environment;
    if (!APPLE_BUNDLE_ID || !APPLE_APP_ID || !APPLE_ROOT_CA_PATHS) {
      throw new ServiceUnavailableException({
        code: 'APPLE_VERIFIER_NOT_CONFIGURED',
        message: 'App Store verification is not configured',
      });
    }
    const roots = APPLE_ROOT_CA_PATHS.split(',').map((path) => readFileSync(path.trim()));
    this.production = new SignedDataVerifier(
      roots,
      true,
      Environment.PRODUCTION,
      APPLE_BUNDLE_ID,
      APPLE_APP_ID,
    );
    this.sandbox = new SignedDataVerifier(
      roots,
      true,
      Environment.SANDBOX,
      APPLE_BUNDLE_ID,
      APPLE_APP_ID,
    );
  }
}
