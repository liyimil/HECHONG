import { MembershipRole, PrismaService } from '@hepet/database';
import { HouseholdsService } from './households.service';

describe('HouseholdsService', () => {
  it('creates the household, creator membership, change event and audit in one transaction', async () => {
    const household = {
      id: '11111111-1111-4111-8111-111111111111',
      name: '毛球之家',
      version: 1,
      createdAt: new Date('2026-07-18T08:00:00.000Z'),
    };
    const transaction = {
      household: { create: jest.fn().mockResolvedValue(household) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const service = new HouseholdsService(prisma);

    const result = await service.create('22222222-2222-4222-8222-222222222222', ' 毛球之家 ');
    const createArgument = transaction.household.create.mock.calls[0]?.[0] as unknown as {
      data: { name: string; changeSeq: number; memberships: { create: { role: MembershipRole } } };
    };

    expect(result).toEqual({ ...household, role: MembershipRole.CREATOR });
    expect(createArgument.data.name).toBe('毛球之家');
    expect(createArgument.data.changeSeq).toBe(1);
    expect(createArgument.data.memberships.create.role).toBe(MembershipRole.CREATOR);
    expect(transaction.changeEvent.create).toHaveBeenCalledTimes(1);
    expect(transaction.auditLog.create).toHaveBeenCalledTimes(1);
  });
});
