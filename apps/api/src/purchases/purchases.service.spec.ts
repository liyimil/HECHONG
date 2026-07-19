import { ProductType, PrismaService, PurchaseStatus } from '@hepet/database';
import { AppleTransactionVerifier } from './apple-transaction.verifier';
import { PurchasesService } from './purchases.service';

describe('PurchasesService', () => {
  it('binds a verified StoreKit transaction to the household token and grants family access', async () => {
    const userId = '11111111-1111-4111-8111-111111111111';
    const householdId = '22222222-2222-4222-8222-222222222222';
    const token = '33333333-3333-4333-8333-333333333333';
    const transaction = {
      membership: {
        findFirst: jest.fn().mockResolvedValue({
          household: { purchaseAccountToken: token },
        }),
      },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      product: {
        findFirst: jest.fn().mockResolvedValue({
          id: '44444444-4444-4444-8444-444444444444',
          code: 'FAMILY_ANNUAL',
          type: ProductType.ANNUAL,
        }),
      },
      purchase: {
        findUnique: jest.fn().mockResolvedValue(null),
        upsert: jest.fn().mockResolvedValue({
          id: '55555555-5555-4555-8555-555555555555',
        }),
      },
      entitlement: {
        upsert: jest.fn().mockResolvedValue({
          id: '66666666-6666-4666-8666-666666666666',
        }),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const verifier = {
      verify: jest.fn().mockResolvedValue({
        transactionId: '2000000123456789',
        originalTransactionId: '2000000123456000',
        productId: 'com.hepet.family.annual',
        appAccountToken: token,
        purchaseDate: Date.parse('2026-07-18T08:00:00.000Z'),
        expiresDate: Date.parse('2027-07-18T08:00:00.000Z'),
      }),
    } as unknown as AppleTransactionVerifier;

    const result = await new PurchasesService(prisma, verifier).verifyApple(userId, householdId, {
      requestId: '77777777-7777-4777-8777-777777777777',
      signedTransaction: 'a'.repeat(100),
    });

    expect(result).toMatchObject({ tier: 'FAMILY', historyReadable: true });
    expect(transaction.purchase.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        create: expect.objectContaining({ status: PurchaseStatus.VERIFIED }),
      }),
    );
    expect(transaction.entitlement.upsert).toHaveBeenCalledWith(
      expect.objectContaining({ where: { referenceKey: 'APPLE:2000000123456000' } }),
    );
  });
});
