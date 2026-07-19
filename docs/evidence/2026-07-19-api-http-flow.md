# 2026-07-19 API纵向HTTP流程证据

## 目的

补足“API应用级测试只验证健康检查、核心流程主要由Service单测证明”的证据缺口。测试必须经过真实NestJS `AppModule`、全局ValidationPipe、认证Guard、Prisma和PostgreSQL，而不是直接调用业务Service。

## 测试边界

文件：`apps/api/test/mvp-flow.integration-spec.ts`

真实组件：

- NestJS `AppModule`和全部业务模块装配；
- `/v1` HTTP路由、DTO校验、Guard和统一错误处理；
- 认证Repository、Access Token和PostgreSQL事务；
- 家庭、宠物、计划、今日页、任务完成、时间线、邀请和增量同步Service；
- PostgreSQL 17.10数据库、迁移和约束。

唯一替换项：短信发送Provider。测试Provider只捕获随机生成的6位验证码，避免调用外部短信服务；验证码挑战、摘要、一次性消费、限流、用户和设备创建仍使用真实业务代码及真实PostgreSQL。

## 覆盖流程

1. 创建者请求并验证短信验证码，获得真实Access/Refresh Token。
2. 创建家庭，验证CREATOR角色。
3. 创建宠物。
4. 创建每日计划并生成任务。
5. 读取今日聚合，验证进度`0/1`。
6. 通过HTTP完成任务，并用完全相同的`requestId`重试，验证返回同一记录。
7. 再次读取今日聚合，验证进度`1/1`和执行人。
8. 读取时间线，验证`CARE_TASK_COMPLETED`。
9. 创建邀请并预览，验证响应不泄露Token/家庭码。
10. 第二名用户短信登录、接受邀请并以MEMBER访问家庭。
11. 第二名用户从游标0读取ChangeEvent，验证序号有序、包含任务完成和成员加入，且游标追平。
12. 按已知测试ID清理家庭、任务、记录、幂等、Outbox、挑战、用户和新增限流桶。

## 执行结果

定向命令：

```text
RUN_DATABASE_INTEGRATION=1 npm run test:integration --workspace @hepet/api
```

结果：

```text
PASS test/mvp-flow.integration-spec.ts
PASS src/care-tasks/care-tasks.concurrency.integration-spec.ts
Test Suites: 2 passed, 2 total
Tests:       3 passed, 3 total
```

带真实数据库的全量命令：

```text
RUN_DATABASE_INTEGRATION=1 npm run check
```

结果：

- API：33个suite、75项测试全部通过；
- Worker：6个suite、8项测试全部通过；
- Prettier、ESLint、TypeScript typecheck和所有Node构建通过。

测试后数据库检查：

```text
users=0
households=0
care_tasks=0
care_records=0
idempotency_requests=0
outbox_events=0
verification_challenges=0
```

## 结论和限制

该证据证明核心API纵向流程可以通过真实HTTP栈和真实PostgreSQL协作，不再只依赖Service mock。它不证明移动端到staging的真实网络、Socket三秒P95、真实短信、推送、iOS或真机离线行为；这些仍按任务清单外部验收。
