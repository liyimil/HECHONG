import { PrismaService } from '@hepet/database';
import { ObjectCleanupService } from './object-cleanup.service';

describe('ObjectCleanupService', () => {
  const originalEnv = process.env;

  beforeEach(() => {
    jest.resetModules();
    process.env = {
      ...originalEnv,
      S3_ENDPOINT: 'http://localhost:9000',
      S3_REGION: 'us-east-1',
      S3_BUCKET: 'hepet-private',
      S3_ACCESS_KEY_ID: 'test-key',
      S3_SECRET_ACCESS_KEY: 'test-secret',
    };
  });

  afterEach(() => {
    process.env = originalEnv;
  });

  it('deletes S3 objects for DELETED attachments and removes DB rows', async () => {
    const send = jest.fn().mockResolvedValue({});
    const deleteMany = jest.fn().mockResolvedValue({ count: 1 });
    const prisma = {
      attachment: {
        findMany: jest.fn().mockResolvedValue([
          { id: 'att-1', objectKey: 'uploads/file1.jpg' },
          { id: 'att-2', objectKey: 'uploads/file2.jpg' },
        ]),
        deleteMany,
      },
    } as unknown as PrismaService;

    const service = new ObjectCleanupService(prisma);
    (service as unknown as { client: { send: jest.Mock } }).client = { send };

    const deleted = await service.cleanup();

    expect(deleted).toBe(2);
    expect(send).toHaveBeenCalledTimes(2);
    expect(send).toHaveBeenCalledWith(
      expect.objectContaining({
        input: expect.objectContaining({
          Bucket: 'hepet-private',
          Key: 'uploads/file1.jpg',
        }),
      }),
    );
    expect(deleteMany).toHaveBeenCalledWith({
      where: { id: 'att-1', status: 'DELETED' },
    });
  });

  it('continues processing remaining attachments when one S3 delete fails', async () => {
    const send = jest
      .fn()
      .mockRejectedValueOnce(new Error('AccessDenied'))
      .mockResolvedValueOnce({});
    const deleteMany = jest.fn().mockResolvedValue({ count: 1 });
    const prisma = {
      attachment: {
        findMany: jest.fn().mockResolvedValue([
          { id: 'att-1', objectKey: 'uploads/fail.jpg' },
          { id: 'att-2', objectKey: 'uploads/ok.jpg' },
        ]),
        deleteMany,
      },
    } as unknown as PrismaService;

    const service = new ObjectCleanupService(prisma);
    (service as unknown as { client: { send: jest.Mock } }).client = { send };

    const deleted = await service.cleanup();

    expect(deleted).toBe(1);
    expect(send).toHaveBeenCalledTimes(2);
    expect(deleteMany).toHaveBeenCalledTimes(1);
    expect(deleteMany).toHaveBeenCalledWith({ where: { id: 'att-2', status: 'DELETED' } });
  });

  it('returns 0 when S3 is not configured', async () => {
    delete process.env.S3_ENDPOINT;
    delete process.env.S3_REGION;
    delete process.env.S3_BUCKET;
    delete process.env.S3_ACCESS_KEY_ID;
    delete process.env.S3_SECRET_ACCESS_KEY;

    const findMany = jest.fn();
    const prisma = {
      attachment: {
        findMany,
        deleteMany: jest.fn(),
      },
    } as unknown as PrismaService;

    const deleted = await new ObjectCleanupService(prisma).cleanup();

    expect(deleted).toBe(0);
    expect(findMany).not.toHaveBeenCalled();
  });

  it('is idempotent when attachment is already deleted from DB', async () => {
    const send = jest.fn().mockResolvedValue({});
    const deleteMany = jest.fn().mockResolvedValue({ count: 0 });
    const prisma = {
      attachment: {
        findMany: jest.fn().mockResolvedValue([{ id: 'att-1', objectKey: 'uploads/file1.jpg' }]),
        deleteMany,
      },
    } as unknown as PrismaService;

    const service = new ObjectCleanupService(prisma);
    (service as unknown as { client: { send: jest.Mock } }).client = { send };

    const deleted = await service.cleanup();

    expect(deleted).toBe(1);
    expect(send).toHaveBeenCalledTimes(1);
    expect(deleteMany).toHaveBeenCalledWith({ where: { id: 'att-1', status: 'DELETED' } });
  });
});
