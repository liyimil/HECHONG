import { randomUUID } from 'node:crypto';
import {
  ConflictException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import {
  CopyObjectCommand,
  DeleteObjectCommand,
  GetObjectCommand,
  HeadObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { createPresignedPost } from '@aws-sdk/s3-presigned-post';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { AttachmentStatus, MembershipStatus, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';
import type { CreateUploadIntentDto } from './dto/create-upload-intent.dto';

const uploadTtlSeconds = 10 * 60;
const downloadTtlSeconds = 5 * 60;

@Injectable()
export class AttachmentsService {
  private readonly environment = parseEnvironment();
  private client?: S3Client;

  constructor(private readonly prisma: PrismaService) {}

  async createUploadIntent(userId: string, householdId: string, input: CreateUploadIntentDto) {
    await this.requireMembership(userId, householdId);
    await this.validateTargets(householdId, input.petId, input.careRecordId);
    const existing = await this.prisma.attachment.findUnique({
      where: { createdByUserId_requestId: { createdByUserId: userId, requestId: input.requestId } },
    });
    const attachment =
      existing ??
      (await this.prisma.attachment.create({
        data: {
          householdId,
          createdByUserId: userId,
          requestId: input.requestId,
          ...(input.petId ? { petId: input.petId } : {}),
          ...(input.careRecordId ? { careRecordId: input.careRecordId } : {}),
          objectKey: this.objectKey(householdId, input.mediaType),
          mediaType: input.mediaType,
          sizeBytes: input.sizeBytes,
          sha256: input.sha256,
        },
      }));
    if (
      attachment.householdId !== householdId ||
      attachment.mediaType !== input.mediaType ||
      attachment.sizeBytes !== input.sizeBytes ||
      attachment.sha256 !== input.sha256
    ) {
      throw new ConflictException('The requestId was already used for different attachment input');
    }
    if (attachment.status !== AttachmentStatus.PENDING) {
      throw new ConflictException('Attachment upload is no longer pending');
    }
    const { client, bucket } = this.storage();
    const post = await createPresignedPost(client, {
      Bucket: bucket,
      Key: attachment.objectKey,
      Expires: uploadTtlSeconds,
      Fields: {
        'Content-Type': attachment.mediaType,
        'x-amz-meta-sha256': attachment.sha256,
      },
      Conditions: [
        ['content-length-range', attachment.sizeBytes, attachment.sizeBytes],
        ['eq', '$Content-Type', attachment.mediaType],
        ['eq', '$x-amz-meta-sha256', attachment.sha256],
      ],
    });
    return { attachmentId: attachment.id, upload: post, expiresInSeconds: uploadTtlSeconds };
  }

  async complete(userId: string, householdId: string, attachmentId: string) {
    await this.requireMembership(userId, householdId);
    const attachment = await this.prisma.attachment.findFirst({
      where: { id: attachmentId, householdId, createdByUserId: userId },
    });
    if (!attachment) throw new NotFoundException('Attachment does not exist');
    if (attachment.status === AttachmentStatus.READY) return this.readyResponse(attachment);
    if (attachment.status !== AttachmentStatus.PENDING) {
      throw new ConflictException('Attachment cannot be completed');
    }
    const { client, bucket } = this.storage();
    const object = await client.send(
      new HeadObjectCommand({ Bucket: bucket, Key: attachment.objectKey }),
    );
    if (
      object.ContentLength !== attachment.sizeBytes ||
      object.ContentType !== attachment.mediaType ||
      object.Metadata?.sha256 !== attachment.sha256
    ) {
      throw new ConflictException({
        code: 'ATTACHMENT_VALIDATION_FAILED',
        message: 'Uploaded object metadata does not match the upload intent',
      });
    }
    const readyObjectKey = attachment.objectKey.replace(/^pending\//, 'ready/');
    await client.send(
      new CopyObjectCommand({
        Bucket: bucket,
        CopySource: `${bucket}/${attachment.objectKey}`,
        Key: readyObjectKey,
        ContentType: attachment.mediaType,
        Metadata: { sha256: attachment.sha256 },
        MetadataDirective: 'REPLACE',
      }),
    );
    const readyAt = new Date();
    const changed = await this.prisma.attachment.updateMany({
      where: { id: attachmentId, status: AttachmentStatus.PENDING },
      data: { status: AttachmentStatus.READY, readyAt, objectKey: readyObjectKey },
    });
    if (changed.count !== 1) throw new ConflictException('Attachment state changed');
    await client.send(new DeleteObjectCommand({ Bucket: bucket, Key: attachment.objectKey }));
    await this.prisma.auditLog.create({
      data: {
        householdId,
        actorUserId: userId,
        action: 'ATTACHMENT_READY',
        resourceType: 'ATTACHMENT',
        resourceId: attachmentId,
        afterData: { mediaType: attachment.mediaType, sizeBytes: attachment.sizeBytes },
      },
    });
    return { attachmentId, status: AttachmentStatus.READY, readyAt: readyAt.toISOString() };
  }

  async download(userId: string, householdId: string, attachmentId: string) {
    await this.requireMembership(userId, householdId);
    const attachment = await this.prisma.attachment.findFirst({
      where: { id: attachmentId, householdId, status: AttachmentStatus.READY },
    });
    if (!attachment) throw new NotFoundException('Attachment does not exist');
    const { client, bucket } = this.storage();
    const url = await getSignedUrl(
      client,
      new GetObjectCommand({
        Bucket: bucket,
        Key: attachment.objectKey,
        ResponseContentType: attachment.mediaType,
        ResponseContentDisposition: 'attachment',
      }),
      { expiresIn: downloadTtlSeconds },
    );
    return { url, expiresInSeconds: downloadTtlSeconds };
  }

  private async requireMembership(userId: string, householdId: string): Promise<void> {
    const membership = await this.prisma.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { id: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
  }

  private async validateTargets(
    householdId: string,
    petId: string | undefined,
    careRecordId: string | undefined,
  ): Promise<void> {
    if (petId) {
      const pet = await this.prisma.pet.findFirst({
        where: { id: petId, householdId, deletedAt: null },
        select: { id: true },
      });
      if (!pet) throw new NotFoundException('Pet does not exist');
    }
    if (careRecordId) {
      const record = await this.prisma.careRecord.findFirst({
        where: { id: careRecordId, task: { householdId } },
        select: { id: true },
      });
      if (!record) throw new NotFoundException('Care record does not exist');
    }
  }

  private storage(): { client: S3Client; bucket: string } {
    const config = this.environment;
    if (
      !config.S3_ENDPOINT ||
      !config.S3_REGION ||
      !config.S3_BUCKET ||
      !config.S3_ACCESS_KEY_ID ||
      !config.S3_SECRET_ACCESS_KEY
    ) {
      throw new ServiceUnavailableException({
        code: 'PRIVATE_STORAGE_NOT_CONFIGURED',
        message: 'Private attachment storage is not configured',
      });
    }
    this.client ??= new S3Client({
      endpoint: config.S3_ENDPOINT,
      region: config.S3_REGION,
      forcePathStyle: config.S3_FORCE_PATH_STYLE === 'true',
      credentials: {
        accessKeyId: config.S3_ACCESS_KEY_ID,
        secretAccessKey: config.S3_SECRET_ACCESS_KEY,
      },
    });
    return { client: this.client, bucket: config.S3_BUCKET };
  }

  private objectKey(householdId: string, mediaType: CreateUploadIntentDto['mediaType']): string {
    const extension =
      mediaType === 'image/jpeg' ? 'jpg' : mediaType === 'image/png' ? 'png' : 'pdf';
    return `pending/households/${householdId}/${randomUUID()}.${extension}`;
  }

  private readyResponse(attachment: {
    id: string;
    status: AttachmentStatus;
    readyAt: Date | null;
  }) {
    return {
      attachmentId: attachment.id,
      status: attachment.status,
      readyAt: attachment.readyAt?.toISOString() ?? null,
    };
  }
}
