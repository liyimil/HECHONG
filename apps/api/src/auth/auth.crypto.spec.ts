import { BadRequestException } from '@nestjs/common';
import { hashOpaqueToken, keyedHash, normalizeMainlandPhone, safeHashEquals } from './auth.crypto';

describe('auth crypto helpers', () => {
  it.each(['13800138000', '+86 138-0013-8000', '8613800138000'])('normalizes %s', (phone) => {
    expect(normalizeMainlandPhone(phone)).toBe('+8613800138000');
  });

  it('rejects invalid mainland phone numbers', () => {
    expect(() => normalizeMainlandPhone('12345')).toThrow(BadRequestException);
  });

  it('compares deterministic hashes safely', () => {
    const first = keyedHash('value', 'secret');
    const second = keyedHash('value', 'secret');
    const other = hashOpaqueToken('other');

    expect(safeHashEquals(first, second)).toBe(true);
    expect(safeHashEquals(first, other)).toBe(false);
  });
});
