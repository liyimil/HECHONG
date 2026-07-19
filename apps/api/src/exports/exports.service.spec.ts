import { MembershipRole, PrismaService } from '@hepet/database';
import { ExportsService } from './exports.service';

describe('ExportsService', () => {
  it('exports authenticated household data and neutralizes spreadsheet formulas', async () => {
    const householdId = '11111111-1111-4111-8111-111111111111';
    const transaction = {
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.CREATOR }) },
      household: {
        findUnique: jest.fn().mockResolvedValue({
          id: householdId,
          name: '=HYPERLINK("bad")',
          version: 1,
        }),
      },
      pet: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: '22222222-2222-4222-8222-222222222222',
            name: 'Mimi, Cat',
            species: 'CAT',
            birthDate: null,
            weightGrams: 4500,
            version: 1,
            deletedAt: null,
          },
        ]),
      },
      careTask: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const csv = await new ExportsService(prisma).csv(
      '33333333-3333-4333-8333-333333333333',
      householdId,
    );

    expect(csv).toContain('entity_type,entity_id');
    expect(csv).toContain("'=HYPERLINK");
    expect(csv).toContain('"Mimi, Cat"');
    expect(csv).not.toContain('phone');
  });
});
