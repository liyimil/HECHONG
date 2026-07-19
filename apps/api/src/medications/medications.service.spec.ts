import { MembershipRole, Prisma, PrismaService } from '@hepet/database';
import { MedicationsService } from './medications.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

describe('MedicationsService', () => {
  it('closes the old immutable dose version and appends a new one without touching task history', async () => {
    const userId = '11111111-1111-4111-8111-111111111111';
    const householdId = '22222222-2222-4222-8222-222222222222';
    const medicationId = '33333333-3333-4333-8333-333333333333';
    const petId = '44444444-4444-4444-8444-444444444444';
    const previous = {
      id: '55555555-5555-4555-8555-555555555555',
      medicationId,
      version: 1,
      doseValue: new Prisma.Decimal('2.5000'),
      doseUnit: 'MG',
      administrationRoute: 'ORAL',
      effectiveFrom: new Date('2026-07-01T00:00:00.000Z'),
      effectiveTo: null,
      createdByUserId: userId,
      createdAt: new Date('2026-07-01T00:00:00.000Z'),
    };
    const current = {
      ...previous,
      id: '66666666-6666-4666-8666-666666666666',
      version: 2,
      doseValue: new Prisma.Decimal('3.0000'),
      effectiveFrom: new Date('2026-07-20T00:00:00.000Z'),
    };
    const medicationVersionUpdate = jest
      .fn()
      .mockResolvedValue({ ...previous, effectiveTo: current.effectiveFrom });
    const transaction = {
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }) },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      medication: {
        findFirst: jest.fn().mockResolvedValue({
          id: medicationId,
          householdId,
          petId,
          name: 'Medicine',
          version: 1,
          versions: [previous],
        }),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: jest.fn().mockResolvedValue({
          id: medicationId,
          householdId,
          petId,
          name: 'Medicine',
          version: 2,
        }),
      },
      medicationVersion: {
        update: medicationVersionUpdate,
        create: jest.fn().mockResolvedValue(current),
      },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 11n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const entitlement = {
      assertCanAddMedication: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService;
    const response = await new MedicationsService(prisma, entitlement).createVersion(
      userId,
      householdId,
      medicationId,
      {
        requestId: '77777777-7777-4777-8777-777777777777',
        expectedVersion: 1,
        doseValue: '3.0000',
        doseUnit: 'MG',
        administrationRoute: 'ORAL',
        effectiveFrom: '2026-07-20T00:00:00.000Z',
      },
    );

    expect(response.currentVersion.version).toBe(2);
    expect(response.currentVersion.doseValue).toBe('3');
    expect(medicationVersionUpdate).toHaveBeenCalledWith({
      where: { id: previous.id },
      data: { effectiveTo: current.effectiveFrom },
    });
    expect('careTask' in transaction).toBe(false);
  });
});
