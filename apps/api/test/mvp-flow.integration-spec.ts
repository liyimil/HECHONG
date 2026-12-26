import { randomInt, randomUUID } from 'node:crypto';
import type { Server } from 'node:http';
import { ValidationPipe, type INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, PrismaService } from '@hepet/database';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { SMS_PROVIDER } from '../src/auth/auth.constants';
import type { SmsProvider } from '../src/auth/sms.provider';
import { HttpExceptionFilter } from '../src/common/filters/http-exception.filter';

Object.assign(process.env, {
  NODE_ENV: 'test',
  JWT_ACCESS_SECRET:
    process.env.JWT_ACCESS_SECRET ?? 'test-access-secret-with-at-least-32-characters',
  JWT_REFRESH_SECRET:
    process.env.JWT_REFRESH_SECRET ?? 'test-refresh-secret-with-at-least-32-characters',
  SMS_CODE_SECRET: process.env.SMS_CODE_SECRET ?? 'test-sms-secret-with-at-least-32-characters',
  INVITATION_TOKEN_SECRET:
    process.env.INVITATION_TOKEN_SECRET ?? 'test-invitation-secret-with-at-least-32-characters',
  PUSH_TOKEN_SECRET:
    process.env.PUSH_TOKEN_SECRET ?? 'test-push-token-secret-with-at-least-32-characters',
  PUSH_TOKEN_ENCRYPTION_KEY: process.env.PUSH_TOKEN_ENCRYPTION_KEY ?? '0'.repeat(64),
  INTERNAL_ADMIN_SECRET:
    process.env.INTERNAL_ADMIN_SECRET ?? 'test-internal-admin-secret-with-at-least-32-characters',
  RATE_LIMIT_SECRET:
    process.env.RATE_LIMIT_SECRET ?? 'test-rate-limit-secret-with-at-least-32-characters',
});

const integration = process.env.RUN_DATABASE_INTEGRATION === '1' ? describe : describe.skip;

interface AuthResponse {
  userId: string;
  deviceId: string;
  accessToken: string;
  refreshToken: string;
}

interface SentCode {
  phone: string;
  code: string;
}

class CapturingSmsProvider implements SmsProvider {
  readonly sent: SentCode[] = [];

  sendVerificationCode(phone: string, code: string): Promise<void> {
    this.sent.push({ phone, code });
    return Promise.resolve();
  }

  latestFor(phone: string): string {
    const normalized = phone.startsWith('+86') ? phone : `+86${phone}`;
    const code = this.sent.findLast((message) => message.phone === normalized)?.code;
    if (!code) throw new Error(`No captured SMS code for ${normalized}`);
    return code;
  }
}

function bodyAs<T>(response: request.Response): T {
  return response.body as T;
}

function mainlandPhone(): string {
  return `139${randomInt(0, 100_000_000).toString().padStart(8, '0')}`;
}

function shanghaiDate(): string {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(new Date());
  const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${values.year}-${values.month}-${values.day}`;
}

integration('MVP application HTTP flow with PostgreSQL', () => {
  const sms = new CapturingSmsProvider();
  const challengeIds: string[] = [];
  const userIds: string[] = [];
  const aggregateIds: string[] = [];
  let initialRateLimitKeys = new Set<string>();
  let app: INestApplication | undefined;
  let prisma: PrismaService | undefined;
  let householdId: string | undefined;

  function server(): Server {
    if (!app) throw new Error('Test application has not been initialized');
    return app.getHttpServer() as Server;
  }

  async function login(phone: string): Promise<AuthResponse> {
    const challengeResponse = await request(server())
      .post('/v1/auth/sms/request')
      .send({ phone, consentVersion: '2026-07-18-v1' })
      .expect(202);
    const challenge = bodyAs<{ challengeId: string; expiresInSeconds: number }>(challengeResponse);
    challengeIds.push(challenge.challengeId);
    expect(challenge.expiresInSeconds).toBe(300);

    const verifyResponse = await request(server())
      .post('/v1/auth/sms/verify')
      .send({
        challengeId: challenge.challengeId,
        phone,
        code: sms.latestFor(phone),
        platform: 'ANDROID',
      })
      .expect(200);
    const auth = bodyAs<AuthResponse>(verifyResponse);
    userIds.push(auth.userId);
    expect(auth.accessToken).toEqual(expect.any(String));
    expect(auth.refreshToken).toEqual(expect.any(String));
    return auth;
  }

  beforeAll(async () => {
    if (!process.env.DATABASE_URL) {
      throw new Error('DATABASE_URL is required for RUN_DATABASE_INTEGRATION=1');
    }
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(SMS_PROVIDER)
      .useValue(sms)
      .compile();
    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('v1');
    app.useGlobalFilters(new HttpExceptionFilter());
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
    );
    const database = app.get(PrismaService);
    prisma = database;
    await database.$connect();
    initialRateLimitKeys = new Set(
      (await database.rateLimitBucket.findMany({ select: { key: true } })).map((row) => row.key),
    );
    await app.init();
  });

  afterAll(async () => {
    if (prisma) {
      if (householdId) {
        await prisma.notification.deleteMany({ where: { householdId } });
        await prisma.careRecord.deleteMany({ where: { task: { householdId } } });
        await prisma.idempotencyRequest.deleteMany({ where: { userId: { in: userIds } } });
        await prisma.outboxEvent.deleteMany({ where: { aggregateId: { in: aggregateIds } } });
        await prisma.auditLog.deleteMany({ where: { householdId } });
        await prisma.careTask.deleteMany({ where: { householdId } });
        await prisma.carePlan.deleteMany({ where: { householdId } });
        await prisma.invitation.deleteMany({ where: { householdId } });
        await prisma.pet.deleteMany({ where: { householdId } });
        await prisma.membership.deleteMany({ where: { householdId } });
        await prisma.household.deleteMany({ where: { id: householdId } });
      }
      await prisma.verificationChallenge.deleteMany({ where: { id: { in: challengeIds } } });
      if (userIds.length > 0) {
        await prisma.idempotencyRequest.deleteMany({ where: { userId: { in: userIds } } });
        await prisma.user.deleteMany({ where: { id: { in: userIds } } });
      }
      const createdRateLimitKeys = (
        await prisma.rateLimitBucket.findMany({ select: { key: true } })
      )
        .map((row) => row.key)
        .filter((key) => !initialRateLimitKeys.has(key));
      await prisma.rateLimitBucket.deleteMany({ where: { key: { in: createdRateLimitKeys } } });
    }
    await app?.close();
  });

  it('runs login, care, skip, revoke, correct, export, invitation, member removal and sync through the real HTTP stack', async () => {
    const creator = await login(mainlandPhone());
    const memberPhone = mainlandPhone();

    const householdResponse = await request(server())
      .post('/v1/households')
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({ name: 'HTTP纵向测试家庭' })
      .expect(201);
    const household = bodyAs<{ id: string; name: string; role: string }>(householdResponse);
    householdId = household.id;
    aggregateIds.push(household.id);
    expect(household).toMatchObject({ name: 'HTTP纵向测试家庭', role: 'CREATOR' });

    const petResponse = await request(server())
      .post(`/v1/households/${household.id}/pets`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({ name: '团子', species: 'CAT', weightGrams: 4200 })
      .expect(201);
    const pet = bodyAs<{ id: string; name: string; species: string }>(petResponse);
    aggregateIds.push(pet.id);
    expect(pet).toMatchObject({ name: '团子', species: 'CAT' });

    const planResponse = await request(server())
      .post(`/v1/households/${household.id}/care-plans`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        petId: pet.id,
        name: '早餐',
        taskType: 'FEEDING',
        riskLevel: 'MEDIUM',
        timezone: 'Asia/Shanghai',
        scheduleType: 'DAILY_FIXED',
        localTime: '08:00',
        windowMinutes: 90,
        startDate: shanghaiDate(),
      })
      .expect(201);
    const plan = bodyAs<{ id: string; generatedTaskCount: number }>(planResponse);
    aggregateIds.push(plan.id);
    expect(plan.generatedTaskCount).toBeGreaterThanOrEqual(1);

    if (!prisma) throw new Error('Database unavailable');
    const future = await prisma.careTask.findFirstOrThrow({
      where: { planId: plan.id },
      orderBy: { scheduledStartAt: 'desc' },
    });
    aggregateIds.push(future.id);
    const reminder = await prisma.notification.create({
      data: {
        householdId: household.id,
        taskId: future.id,
        recipientUserId: creator.userId,
        type: 'DUE',
        scheduledAt: future.scheduledStartAt,
        dedupeKey: randomUUID(),
        payload: {},
      },
    });
    const taskPath = `/v1/households/${household.id}/care-tasks/${future.id}`;
    const now = Date.now();
    await prisma.notification.createMany({
      data: [
        { status: 'SCHEDULED', retryAt: new Date(now + 60_000) },
        { status: 'FAILED', lastErrorCode: 'DELIVERY_UNKNOWN' },
        { status: 'SENT', sentAt: new Date(now - 10_000) },
      ].map((item) => ({
        ...item,
        status: item.status as 'SCHEDULED' | 'FAILED' | 'SENT',
        householdId: household.id,
        recipientUserId: creator.userId,
        type: 'DUE' as const,
        scheduledAt: new Date(now - 100_000),
        dedupeKey: randomUUID(),
        payload: {},
      })),
    });
    const metrics = await request(server())
      .get('/v1/internal/metrics')
      .set('x-internal-admin-secret', process.env.INTERNAL_ADMIN_SECRET!)
      .expect(200);
    expect(metrics.text).toMatch(/^hepet_notification_delay_p95_seconds 90$/m);
    expect(metrics.text).toMatch(/^hepet_notification_delivery_unknown 1$/m);
    expect(metrics.text).toMatch(/^hepet_notification_backlog 1$/m);
    expect(metrics.text).not.toContain(household.id);
    const change = {
      requestId: randomUUID(),
      expectedVersion: future.version,
      scheduledStartAt: new Date(future.scheduledStartAt.getTime() + 600000).toISOString(),
    };
    for (let attempt = 0; attempt < 2; attempt++) {
      await request(server())
        .patch(taskPath)
        .set('authorization', `Bearer ${creator.accessToken}`)
        .send(change)
        .expect(200);
    }
    expect(
      await prisma.notification.findUniqueOrThrow({ where: { id: reminder.id } }),
    ).toMatchObject({ status: 'CANCELED' });
    const moved = await prisma.careTask.findUniqueOrThrow({ where: { id: future.id } });
    expect(moved.originalStartAt).toEqual(future.scheduledStartAt);
    expect(moved.version).toBe(future.version + 1);
    expect(moved.scheduledStartAt.toISOString()).toBe(change.scheduledStartAt);
    const projected = await prisma.careTask.createMany({
      data: [{ ...future, id: randomUUID(), medicationSnapshot: Prisma.DbNull }],
      skipDuplicates: true,
    });
    expect(projected.count).toBe(0);
    await request(server())
      .patch(taskPath)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({ requestId: randomUUID(), expectedVersion: moved.version, cancel: true })
      .expect(200);
    expect(await prisma.careTask.findUniqueOrThrow({ where: { id: future.id } })).toMatchObject({
      status: 'CANCELED',
    });

    const todayBeforeResponse = await request(server())
      .get(`/v1/households/${household.id}/today?timezone=Asia%2FShanghai`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    const todayBefore = bodyAs<{
      progress: { completed: number; total: number };
      tasks: Array<{ id: string; version: number; status: string }>;
    }>(todayBeforeResponse);
    expect(todayBefore.progress).toEqual({ completed: 0, total: 1, ratio: 0 });
    const task = todayBefore.tasks[0];
    expect(task).toBeDefined();
    if (!task) throw new Error('Today response did not contain the generated task');
    aggregateIds.push(task.id);

    const completionRequest = {
      requestId: randomUUID(),
      expectedVersion: task.version,
      performedAt: new Date().toISOString(),
      source: 'APP',
    };
    const firstCompletionResponse = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${task.id}/complete`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send(completionRequest)
      .expect(201);
    const firstCompletion = bodyAs<{
      task: { id: string; status: string; version: number };
      record: { id: string; actorUserId: string };
    }>(firstCompletionResponse);
    aggregateIds.push(firstCompletion.record.id);
    expect(firstCompletion.task).toMatchObject({ id: task.id, status: 'COMPLETED' });
    expect(firstCompletion.record.actorUserId).toBe(creator.userId);

    const retriedCompletionResponse = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${task.id}/complete`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send(completionRequest)
      .expect(201);
    expect(retriedCompletionResponse.body).toEqual(firstCompletionResponse.body);

    const todayAfterResponse = await request(server())
      .get(`/v1/households/${household.id}/today?timezone=Asia%2FShanghai`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    const todayAfter = bodyAs<{
      progress: { completed: number; total: number; ratio: number };
      tasks: Array<{ id: string; latestRecord: { actor: { id: string } } | null }>;
    }>(todayAfterResponse);
    expect(todayAfter.progress).toEqual({ completed: 1, total: 1, ratio: 1 });
    expect(todayAfter.tasks[0]?.latestRecord?.actor.id).toBe(creator.userId);

    const timelineResponse = await request(server())
      .get(`/v1/households/${household.id}/timeline?limit=50`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    const timeline = bodyAs<{ items: Array<{ action: string; resourceId: string }> }>(
      timelineResponse,
    );
    expect(timeline.items).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ action: 'CARE_TASK_COMPLETED', resourceId: task.id }),
      ]),
    );

    const invitationResponse = await request(server())
      .post(`/v1/households/${household.id}/invitations`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({ requestId: randomUUID(), role: 'MEMBER', expiresInHours: 24, maxUses: 1 })
      .expect(201);
    const invitation = bodyAs<{ id: string; token: string; code: string; role: string }>(
      invitationResponse,
    );
    aggregateIds.push(invitation.id);
    expect(invitation.role).toBe('MEMBER');

    const previewResponse = await request(server())
      .get(`/v1/invitations/preview?token=${encodeURIComponent(invitation.token)}`)
      .expect(200);
    const preview = bodyAs<{
      household: { id: string; name: string };
      pets: Array<{ id: string; name: string }>;
      role: string;
    }>(previewResponse);
    expect(preview).toMatchObject({
      household: { id: household.id, name: household.name },
      pets: [{ id: pet.id, name: pet.name }],
      role: 'MEMBER',
    });
    expect(JSON.stringify(preview)).not.toContain(invitation.token);
    expect(JSON.stringify(preview)).not.toContain(invitation.code);

    const member = await login(memberPhone);
    const invitationsPath = `/v1/households/${household.id}/invitations`;
    const createBody = { requestId: randomUUID(), role: 'MEMBER' };
    const createAnother = () =>
      request(server())
        .post(invitationsPath)
        .set('authorization', `Bearer ${creator.accessToken}`)
        .send(createBody)
        .expect(201);
    const another = bodyAs<{ id: string; token: string; code: string }>(await createAnother());
    aggregateIds.push(another.id);
    expect((await createAnother()).body).toEqual(another);
    const replay = await prisma.idempotencyRequest.findFirstOrThrow({
      where: { requestId: createBody.requestId },
    });
    expect(replay.responseBody).not.toHaveProperty('token');
    expect(replay.responseBody).not.toHaveProperty('code');
    const list = () =>
      request(server())
        .get(invitationsPath)
        .set('authorization', `Bearer ${creator.accessToken}`)
        .expect(200);
    const active = bodyAs<Array<{ id: string }>>(await list());
    expect(active.map((item) => item.id)).toContain(another.id);
    for (const item of active) {
      expect(Object.keys(item).sort()).toEqual([
        'createdAt',
        'createdBy',
        'expiresAt',
        'id',
        'maxUses',
        'role',
        'usedCount',
      ]);
    }
    const revokeId = randomUUID();
    for (let attempt = 0; attempt < 2; attempt++) {
      await request(server())
        .post(`${invitationsPath}/${another.id}/revoke`)
        .set('authorization', `Bearer ${creator.accessToken}`)
        .send({ requestId: revokeId })
        .expect(201);
    }
    expect(
      await prisma.auditLog.count({
        where: { resourceId: another.id, action: 'INVITATION_REVOKED' },
      }),
    ).toBe(1);
    for (const credential of [{ code: another.code }, { token: another.token }]) {
      await request(server()).get('/v1/invitations/preview').query(credential).expect(410);
      await request(server())
        .post('/v1/invitations/accept')
        .set('authorization', `Bearer ${member.accessToken}`)
        .send({ requestId: randomUUID(), ...credential })
        .expect(410);
    }
    const acceptanceResponse = await request(server())
      .post('/v1/invitations/accept')
      .set('authorization', `Bearer ${member.accessToken}`)
      .send({ requestId: randomUUID(), token: invitation.token })
      .expect(201);
    const acceptance = bodyAs<{
      householdId: string;
      membershipId: string;
      role: string;
      alreadyMember: boolean;
    }>(acceptanceResponse);
    aggregateIds.push(acceptance.membershipId);
    expect((await list()).body).toEqual([]);
    await request(server())
      .get(invitationsPath)
      .set('authorization', `Bearer ${member.accessToken}`)
      .expect(403);
    expect(acceptance).toMatchObject({
      householdId: household.id,
      role: 'MEMBER',
      alreadyMember: false,
    });

    await request(server())
      .get(`/v1/households/${household.id}`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .expect(200)
      .expect(({ body }) => {
        expect(body).toMatchObject({ id: household.id, role: 'MEMBER' });
      });

    const changesResponse = await request(server())
      .get(`/v1/households/${household.id}/sync/changes?after=0&limit=100`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .expect(200);
    const changes = bodyAs<{
      events: Array<{ seq: string; resourceType: string; changeType: string }>;
      nextCursor: string;
      householdCursor: string;
      hasMore: boolean;
    }>(changesResponse);
    expect(changes.events.map((event) => BigInt(event.seq))).toEqual(
      [...changes.events.map((event) => BigInt(event.seq))].sort((left, right) =>
        left < right ? -1 : left > right ? 1 : 0,
      ),
    );
    expect(changes.events).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ resourceType: 'CARE_TASK', changeType: 'COMPLETED' }),
        expect.objectContaining({ resourceType: 'MEMBERSHIP', changeType: 'JOINED' }),
      ]),
    );
    expect(changes.nextCursor).toBe(changes.householdCursor);
    expect(changes.hasMore).toBe(false);

    // ── Skip task (second care plan) ──────────────────────────────────
    const skipPlanResponse = await request(server())
      .post(`/v1/households/${household.id}/care-plans`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        petId: pet.id,
        name: '午餐',
        taskType: 'FEEDING',
        riskLevel: 'LOW',
        timezone: 'Asia/Shanghai',
        scheduleType: 'DAILY_FIXED',
        localTime: '12:00',
        windowMinutes: 60,
        startDate: shanghaiDate(),
      })
      .expect(201);
    const skipPlan = bodyAs<{ id: string; generatedTaskCount: number }>(skipPlanResponse);
    aggregateIds.push(skipPlan.id);
    expect(skipPlan.generatedTaskCount).toBeGreaterThanOrEqual(1);

    const todayForSkipResponse = await request(server())
      .get(`/v1/households/${household.id}/today?timezone=Asia%2FShanghai`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    const todayForSkip = bodyAs<{
      tasks: Array<{ id: string; version: number; status: string; name: string }>;
    }>(todayForSkipResponse);
    const skipTask = todayForSkip.tasks.find((t) => t.name === '午餐' && t.status === 'SCHEDULED');
    expect(skipTask).toBeDefined();
    if (!skipTask) throw new Error('Skip task not found in today response');
    aggregateIds.push(skipTask.id);

    const skipResponse = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${skipTask.id}/skip`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedVersion: skipTask.version,
        reasonCode: 'NOT_NEEDED',
        source: 'APP',
      })
      .expect(201);
    const skipResult = bodyAs<{
      task: { id: string; status: string };
      record?: { id: string; type: string; reasonCode: string };
    }>(skipResponse);
    expect(skipResult.task).toMatchObject({ id: skipTask.id, status: 'SKIPPED' });
    expect(skipResult.record?.type).toBe('SKIP');
    expect(skipResult.record?.reasonCode).toBe('NOT_NEEDED');
    if (skipResult.record) aggregateIds.push(skipResult.record.id);

    // ── Revoke care record (undo the first completion) ────────────────
    await request(server())
      .post(`/v1/households/${household.id}/care-records/${firstCompletion.record.id}/revoke`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedTaskVersion: firstCompletion.task.version,
        reasonCode: 'NOT_PERFORMED',
      })
      .expect(403);
    const revokeResponse = await request(server())
      .post(`/v1/households/${household.id}/care-records/${firstCompletion.record.id}/revoke`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedTaskVersion: firstCompletion.task.version,
        reasonCode: 'NOT_PERFORMED',
      })
      .expect(201);
    const revokeResult = bodyAs<{
      task: { id: string; status: string; version: number };
      originalRecord: { id: string; validity: string };
      appendedRecord: { id: string; type: string; reasonCode: string };
    }>(revokeResponse);
    expect(revokeResult.originalRecord.validity).toBe('REVOKED');
    expect(revokeResult.appendedRecord.type).toBe('REVOCATION');
    expect(revokeResult.appendedRecord.reasonCode).toBe('NOT_PERFORMED');
    aggregateIds.push(revokeResult.appendedRecord.id);

    const memberCompletion = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${task.id}/complete`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .send({ requestId: randomUUID(), expectedVersion: revokeResult.task.version, source: 'APP' })
      .expect(201);
    const memberResult = bodyAs<{ task: { version: number }; record: { id: string } }>(
      memberCompletion,
    );
    aggregateIds.push(memberResult.record.id);
    const undoBody = {
      requestId: randomUUID(),
      expectedTaskVersion: memberResult.task.version,
      reasonCode: 'NOT_PERFORMED',
    };
    const undo = () =>
      request(server())
        .post(`/v1/households/${household.id}/care-records/${memberResult.record.id}/revoke`)
        .set('authorization', `Bearer ${member.accessToken}`)
        .send(undoBody)
        .expect(201);
    const [undone, undoReplay] = await Promise.all([undo(), undo()]);
    expect(undoReplay.body).toEqual(undone.body);
    expect(undone.body).toMatchObject({
      originalRecord: { validity: 'REVOKED' },
      appendedRecord: { type: 'REVOCATION', actorUserId: member.userId },
      task: { version: memberResult.task.version + 1, completedAt: null },
    });
    aggregateIds.push(bodyAs<{ appendedRecord: { id: string } }>(undone).appendedRecord.id);

    // ── Correct care record (create a new completion, then correct it) ─
    const correctPlanResponse = await request(server())
      .post(`/v1/households/${household.id}/care-plans`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        petId: pet.id,
        name: '晚餐',
        taskType: 'FEEDING',
        riskLevel: 'LOW',
        timezone: 'Asia/Shanghai',
        scheduleType: 'DAILY_FIXED',
        localTime: '18:00',
        windowMinutes: 60,
        startDate: shanghaiDate(),
      })
      .expect(201);
    const correctPlan = bodyAs<{ id: string; generatedTaskCount: number }>(correctPlanResponse);
    aggregateIds.push(correctPlan.id);
    expect(correctPlan.generatedTaskCount).toBeGreaterThanOrEqual(1);

    const todayForCorrectResponse = await request(server())
      .get(`/v1/households/${household.id}/today?timezone=Asia%2FShanghai`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    const todayForCorrect = bodyAs<{
      tasks: Array<{ id: string; version: number; status: string; name: string }>;
    }>(todayForCorrectResponse);
    const correctTask = todayForCorrect.tasks.find(
      (t) => t.name === '晚餐' && t.status === 'SCHEDULED',
    );
    expect(correctTask).toBeDefined();
    if (!correctTask) throw new Error('Correct task not found in today response');
    aggregateIds.push(correctTask.id);

    const correctCompletionResponse = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${correctTask.id}/complete`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedVersion: correctTask.version,
        performedAt: new Date().toISOString(),
        source: 'APP',
      })
      .expect(201);
    const correctCompletion = bodyAs<{
      task: { id: string; version: number };
      record: { id: string };
    }>(correctCompletionResponse);
    aggregateIds.push(correctCompletion.record.id);

    const correctResponse = await request(server())
      .post(`/v1/households/${household.id}/care-records/${correctCompletion.record.id}/correct`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedTaskVersion: correctCompletion.task.version,
        performedAt: new Date().toISOString(),
        reasonCode: 'WRONG_TIME',
        source: 'APP',
      })
      .expect(201);
    const correctResult = bodyAs<{
      task: { id: string; version: number };
      originalRecord: { id: string; validity: string };
      appendedRecord: { id: string; type: string; reasonCode: string };
    }>(correctResponse);
    expect(correctResult.originalRecord.validity).toBe('SUPERSEDED');
    expect(correctResult.appendedRecord.type).toBe('CORRECTION');
    expect(correctResult.appendedRecord.reasonCode).toBe('WRONG_TIME');
    aggregateIds.push(correctResult.appendedRecord.id);

    const duplicate = await request(server())
      .post(`/v1/households/${household.id}/care-tasks/${correctTask.id}/complete`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .send({ requestId: randomUUID(), expectedVersion: correctTask.version, source: 'OFFLINE' })
      .expect(409);
    expect(duplicate.body).toMatchObject({
      error: {
        code: 'TASK_ALREADY_COMPLETED',
        details: {
          recordId: correctResult.appendedRecord.id,
          recordType: 'CORRECTION',
          actorUserId: creator.userId,
        },
      },
    });

    const metricsAfterConflict = await request(server())
      .get('/v1/internal/metrics')
      .set('x-internal-admin-secret', process.env.INTERNAL_ADMIN_SECRET!)
      .expect(200);
    expect(metricsAfterConflict.text).toMatch(
      /^hepet_completion_duplicates_blocked_total [1-9]\d*$/m,
    );
    expect(metricsAfterConflict.text).toMatch(/^hepet_duplicate_primary_records_24h 0$/m);
    expect(metricsAfterConflict.text).toMatch(/^hepet_high_risk_duplicate_primary_records_24h 0$/m);

    // ── CSV export (creator, before member removal) ───────────────────
    const exportResponse = await request(server())
      .get(`/v1/households/${household.id}/exports/care-data.csv`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .expect(200);
    expect(exportResponse.headers['content-type']).toMatch(/text\/csv/);
    expect(exportResponse.headers['content-disposition']).toMatch(/attachment/);
    const csvText = exportResponse.text;
    expect(csvText.charCodeAt(0)).toBe(0xfeff); // BOM prefix
    expect(csvText).toContain('household');
    expect(csvText).toContain('团子');

    // ── Member removal ────────────────────────────────────────────────
    const removalResponse = await request(server())
      .post(`/v1/households/${household.id}/members/${member.userId}/revoke`)
      .set('authorization', `Bearer ${creator.accessToken}`)
      .send({
        requestId: randomUUID(),
        expectedVersion: 1,
      })
      .expect(201);
    const removal = bodyAs<{
      userId: string;
      status: string;
      version: number;
    }>(removalResponse);
    expect(removal.userId).toBe(member.userId);
    expect(removal.status).toBe('REVOKED');

    // Removed member can no longer access household
    const removedToday = await request(server())
      .get(`/v1/households/${household.id}/today`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .expect(404);
    expect(removedToday.body).toMatchObject({ error: { code: 'HOUSEHOLD_NOT_VISIBLE' } });
    for (const path of ['changes', 'snapshot']) {
      const removedSync = await request(server())
        .get(`/v1/households/${household.id}/sync/${path}`)
        .set('authorization', `Bearer ${member.accessToken}`)
        .expect(404);
      expect(removedSync.body).toMatchObject({ error: { code: 'HOUSEHOLD_NOT_VISIBLE' } });
    }
    await request(server())
      .get(`/v1/households/${household.id}`)
      .set('authorization', `Bearer ${member.accessToken}`)
      .expect(404);
  }, 30_000);
});
