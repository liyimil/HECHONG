import { AttachmentStatus, PrismaService } from '@hepet/database';
import { AttachmentsService } from './attachments.service';

Object.assign(process.env, {
  NODE_ENV: 'test',
  DATABASE_URL: 'postgresql://test:test@localhost:5432/hepet_test',
  REDIS_URL: 'redis://localhost:6379',
  JWT_ACCESS_SECRET: 'test-access-secret-with-at-least-32-characters',
  JWT_REFRESH_SECRET: 'test-refresh-secret-with-at-least-32-characters',
  SMS_CODE_SECRET: 'test-sms-secret-with-at-least-32-characters',
  INVITATION_TOKEN_SECRET: 'test-invitation-secret-with-at-least-32-characters',
  PUSH_TOKEN_SECRET: 'test-push-token-secret-with-at-least-32-characters',
  PUSH_TOKEN_ENCRYPTION_KEY: '0'.repeat(64),
  INTERNAL_ADMIN_SECRET: 'test-internal-admin-secret-with-at-least-32-characters',
  RATE_LIMIT_SECRET: 'test-rate-limit-secret-with-at-least-32-characters',
});

describe('AttachmentsService', () => {
  it('returns an already-ready attachment without issuing or exposing a permanent object URL', async () => {
    const attachment = {
      id: '11111111-1111-4111-8111-111111111111',
      status: AttachmentStatus.READY,
      readyAt: new Date('2026-07-18T08:00:00.000Z'),
    };
    const prisma = {
      membership: { findFirst: jest.fn().mockResolvedValue({ id: 'member' }) },
      attachment: { findFirst: jest.fn().mockResolvedValue(attachment) },
    } as unknown as PrismaService;

    const result = await new AttachmentsService(prisma).complete(
      '22222222-2222-4222-8222-222222222222',
      '33333333-3333-4333-8333-333333333333',
      attachment.id,
    );

    expect(result).toEqual({
      attachmentId: attachment.id,
      status: AttachmentStatus.READY,
      readyAt: '2026-07-18T08:00:00.000Z',
    });
    expect(JSON.stringify(result)).not.toContain('http');
  });
});
