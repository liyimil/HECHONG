import { ForbiddenException } from '@nestjs/common';
import { MembershipRole, PetSpecies, PrismaService } from '@hepet/database';
import { PetsService } from './pets.service';
import { EntitlementsService } from '../entitlements/entitlements.service';

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';

function createPrismaWithRole(role: MembershipRole): {
  prisma: PrismaService;
  transaction: {
    membership: { findFirst: jest.Mock };
    pet: { create: jest.Mock };
    household: { update: jest.Mock };
    changeEvent: { create: jest.Mock };
    auditLog: { create: jest.Mock };
  };
} {
  const transaction = {
    membership: { findFirst: jest.fn().mockResolvedValue({ role }) },
    pet: {
      create: jest.fn().mockResolvedValue({
        id: '33333333-3333-4333-8333-333333333333',
        householdId,
        name: '团子',
        species: PetSpecies.CAT,
        birthDate: null,
        weightGrams: 4500,
        version: 1,
        createdAt: new Date('2026-07-18T08:00:00.000Z'),
      }),
    },
    household: { update: jest.fn().mockResolvedValue({ changeSeq: 2n }) },
    changeEvent: { create: jest.fn().mockResolvedValue({}) },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
  };
  const prisma = {
    $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
      callback(transaction),
    ),
  } as unknown as PrismaService;
  return { prisma, transaction };
}

describe('PetsService', () => {
  it('creates a pet with a household sequence and audit event for an administrator', async () => {
    const { prisma, transaction } = createPrismaWithRole(MembershipRole.ADMIN);
    const service = new PetsService(prisma, {
      assertCanAddPet: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService);

    const pet = await service.create(userId, householdId, {
      name: ' 团子 ',
      species: 'CAT',
      weightGrams: 4500,
    });
    const sequenceArgument = transaction.household.update.mock.calls[0]?.[0] as unknown as {
      data: { changeSeq: { increment: number } };
    };
    const changeArgument = transaction.changeEvent.create.mock.calls[0]?.[0] as unknown as {
      data: { seq: bigint; resourceVer: number; changeType: string };
    };

    expect(pet.name).toBe('团子');
    expect(sequenceArgument.data.changeSeq.increment).toBe(1);
    expect(changeArgument.data.seq).toBe(2n);
    expect(changeArgument.data.resourceVer).toBe(1);
    expect(changeArgument.data.changeType).toBe('CREATED');
    expect(transaction.auditLog.create).toHaveBeenCalledTimes(1);
  });

  it('rejects pet management by a regular family member', async () => {
    const { prisma, transaction } = createPrismaWithRole(MembershipRole.MEMBER);
    const service = new PetsService(prisma, {
      assertCanAddPet: jest.fn().mockResolvedValue(undefined),
    } as unknown as EntitlementsService);

    await expect(
      service.create(userId, householdId, { name: '团子', species: 'CAT' }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(transaction.pet.create).not.toHaveBeenCalled();
  });
});
