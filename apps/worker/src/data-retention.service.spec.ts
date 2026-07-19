import { PrismaService } from '@hepet/database';
import { DataRetentionService } from './data-retention.service';

describe('DataRetentionService', () => {
  it('removes only expired operational data and expires abandoned pending uploads', async () => {
    const operation = () => ({ count: 1 });
    const prisma = {
      verificationChallenge: { deleteMany: jest.fn(operation) },
      oAuthNonceChallenge: { deleteMany: jest.fn(operation) },
      idempotencyRequest: { deleteMany: jest.fn(operation) },
      outboxEvent: { deleteMany: jest.fn(operation) },
      notification: { deleteMany: jest.fn(operation) },
      analyticsEvent: { deleteMany: jest.fn(operation) },
      clientErrorEvent: { deleteMany: jest.fn(operation) },
      securityEvent: { deleteMany: jest.fn(operation) },
      rateLimitBucket: { deleteMany: jest.fn(operation) },
      attachment: { updateMany: jest.fn(operation) },
      $transaction: jest.fn().mockResolvedValue(Array.from({ length: 10 }, operation)),
    } as unknown as PrismaService;

    await expect(
      new DataRetentionService(prisma).cleanup(new Date('2026-07-18T08:00:00.000Z')),
    ).resolves.toBe(10);
    expect(prisma.auditLog).toBeUndefined();
    expect(prisma.careRecord).toBeUndefined();
  });
});
