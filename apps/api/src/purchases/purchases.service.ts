import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import {
  EntitlementSource,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
  ProductType,
  PurchaseStatus,
} from '@hepet/database';
import { AppleTransactionVerifier } from './apple-transaction.verifier';
import type { VerifyApplePurchaseDto } from './dto/verify-apple-purchase.dto';

@Injectable()
export class PurchasesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly appleVerifier: AppleTransactionVerifier,
  ) {}

  async configuration(userId: string, householdId: string) {
    const household = await this.requireCreator(this.prisma, userId, householdId);
    const products = await this.prisma.product.findMany({
      where: { platform: 'IOS', active: true },
      orderBy: { code: 'asc' },
      select: { code: true, type: true, externalId: true },
    });
    return { appAccountToken: household.purchaseAccountToken, products };
  }

  async verifyApple(userId: string, householdId: string, input: VerifyApplePurchaseDto) {
    const decoded = await this.appleVerifier.verify(input.signedTransaction);
    if (!decoded.transactionId || !decoded.productId || !decoded.purchaseDate) {
      throw new UnauthorizedException('Verified transaction is missing required fields');
    }
    const transactionId = decoded.transactionId;
    const productId = decoded.productId;
    const purchaseDate = decoded.purchaseDate;
    const requestHash = createHash('sha256')
      .update(
        JSON.stringify({
          householdId,
          transactionId,
          receiptHash: createHash('sha256').update(input.signedTransaction).digest('hex'),
        }),
      )
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      const household = await this.requireCreator(transaction, userId, householdId);
      if (decoded.appAccountToken !== household.purchaseAccountToken) {
        throw new ForbiddenException({
          code: 'APPLE_ACCOUNT_TOKEN_MISMATCH',
          message: 'The purchase is not associated with this household',
        });
      }
      const priorRequest = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId, requestId: input.requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (priorRequest) {
        if (priorRequest.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return priorRequest.responseBody;
      }
      const product = await transaction.product.findFirst({
        where: { platform: 'IOS', externalId: productId, active: true },
      });
      if (!product) throw new NotFoundException('App Store product is not configured');
      const existing = await transaction.purchase.findUnique({
        where: { externalTransactionId: transactionId },
      });
      if (existing && existing.householdId !== householdId) {
        throw new ConflictException('This App Store transaction is already assigned');
      }
      const purchasedAt = new Date(purchaseDate);
      const expiresAt = decoded.expiresDate ? new Date(decoded.expiresDate) : null;
      const status = decoded.revocationDate ? PurchaseStatus.REVOKED : PurchaseStatus.VERIFIED;
      const receiptHash = createHash('sha256').update(input.signedTransaction).digest('hex');
      const purchase = await transaction.purchase.upsert({
        where: { externalTransactionId: transactionId },
        create: {
          userId,
          householdId,
          productId: product.id,
          platform: 'IOS',
          externalTransactionId: transactionId,
          receiptHash,
          status,
          purchasedAt,
          expiresAt,
        },
        update: { status, expiresAt, receiptHash },
      });
      const referenceKey = `APPLE:${decoded.originalTransactionId ?? transactionId}`;
      const startsAt = purchasedAt;
      const entitlementEndsAt = product.type === ProductType.LIFETIME ? null : expiresAt;
      const entitlement = await transaction.entitlement.upsert({
        where: { referenceKey },
        create: {
          referenceKey,
          householdId,
          productId: product.id,
          purchaseId: purchase.id,
          source: EntitlementSource.PURCHASE,
          startsAt,
          endsAt: entitlementEndsAt,
          revokedAt: decoded.revocationDate ? new Date(decoded.revocationDate) : null,
        },
        update: {
          purchaseId: purchase.id,
          endsAt: entitlementEndsAt,
          revokedAt: decoded.revocationDate ? new Date(decoded.revocationDate) : null,
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'APPLE_PURCHASE_VERIFIED',
          resourceType: 'PURCHASE',
          resourceId: purchase.id,
          afterData: {
            productCode: product.code,
            status,
            purchasedAt: purchasedAt.toISOString(),
            expiresAt: expiresAt?.toISOString() ?? null,
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'HOUSEHOLD',
          aggregateId: householdId,
          eventType: 'ENTITLEMENT_CHANGED',
          payload: { householdId, entitlementId: entitlement.id },
        },
      });
      const response: Prisma.InputJsonObject = {
        purchaseId: purchase.id,
        entitlementId: entitlement.id,
        tier: status === PurchaseStatus.VERIFIED ? 'FAMILY' : 'FREE',
        historyReadable: true,
      };
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId: input.requestId,
          requestHash,
          responseCode: 200,
          responseBody: response,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }

  private async requireCreator(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
  ) {
    const membership = await database.membership.findFirst({
      where: {
        userId,
        householdId,
        role: MembershipRole.CREATOR,
        status: MembershipStatus.ACTIVE,
        household: { deletionRequestedAt: null },
      },
      select: { household: { select: { purchaseAccountToken: true } } },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not payable');
    return membership.household;
  }
}
