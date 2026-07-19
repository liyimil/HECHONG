import { DeleteObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { PrismaService } from '@hepet/database';

const cleanupIntervalMs = 60 * 60 * 1000;

@Injectable()
export class ObjectCleanupService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(ObjectCleanupService.name);
  private timer?: NodeJS.Timeout;
  private client?: S3Client;

  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    await this.cleanup();
    this.timer = setInterval(() => void this.cleanup(), cleanupIntervalMs);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async cleanup(): Promise<number> {
    const config = this.config();
    if (!config) {
      if (process.env.NODE_ENV === 'production') {
        this.logger.error('Private object cleanup is not configured');
      }
      return 0;
    }
    const attachments = await this.prisma.attachment.findMany({
      where: { status: 'DELETED' },
      orderBy: { deletedAt: 'asc' },
      take: 100,
      select: { id: true, objectKey: true },
    });
    let deleted = 0;
    for (const attachment of attachments) {
      try {
        await config.client.send(
          new DeleteObjectCommand({ Bucket: config.bucket, Key: attachment.objectKey }),
        );
        await this.prisma.attachment.deleteMany({
          where: { id: attachment.id, status: 'DELETED' },
        });
        deleted += 1;
      } catch (error) {
        this.logger.error(
          `Private object deletion failed for attachment ${attachment.id}`,
          error instanceof Error ? error.name : 'UnknownError',
        );
      }
    }
    return deleted;
  }

  private config(): { client: S3Client; bucket: string } | null {
    const endpoint = process.env.S3_ENDPOINT;
    const region = process.env.S3_REGION;
    const bucket = process.env.S3_BUCKET;
    const accessKeyId = process.env.S3_ACCESS_KEY_ID;
    const secretAccessKey = process.env.S3_SECRET_ACCESS_KEY;
    if (!endpoint || !region || !bucket || !accessKeyId || !secretAccessKey) return null;
    this.client ??= new S3Client({
      endpoint,
      region,
      forcePathStyle: process.env.S3_FORCE_PATH_STYLE === 'true',
      credentials: { accessKeyId, secretAccessKey },
    });
    return { client: this.client, bucket };
  }
}
