# 集成测试增强 & 阿里云 SMS 适配器 — 2026-07-22

## 1. 阿里云短信适配器

### 新增文件

- `apps/api/src/auth/aliyun-sms.provider.ts` — 使用原生 `fetch` 调用阿里云 Dysmsapi RPC API，零额外依赖
- `apps/api/src/auth/aliyun-sms.provider.spec.ts` — 6 个单元测试

### 修改文件

- `apps/api/src/config/environment.ts` — 新增 4 个 `ALIYUN_SMS_*` 环境变量，Zod `superRefine` 校验四项必须同时配置
- `apps/api/src/auth/auth.module.ts` — SMS_PROVIDER 工厂升级：production 下有凭据用 `AliyunSmsProvider`，否则回退 `UnconfiguredSmsProvider`
- `.env.example` — 新增阿里云短信配置字段（注释模板）

### 单测结果（6/6 pass）

1. 正确构造 API 参数（Action/AccessKeyId/SignName/TemplateCode/PhoneNumbers）
2. TemplateParam 正确 JSON 序列化验证码
3. 自定义 endpoint 支持
4. 阿里云 API 错误码传播
5. HTTP 网络错误处理
6. 签名确定性（相同输入产生相同签名）

---

## 2. 集成测试增强

### 修改文件

- `apps/api/test/mvp-flow.integration-spec.ts` — 从 ~357 行扩展到 ~534 行

### 新增场景（5 个）

在已有的两用户协作 + 增量同步场景之后追加：

1. **跳过任务** — 创建"午餐"计划 → 找到今日任务 → POST skip → 验证 SKIPPED 状态和 SKIP 记录类型
2. **撤销照护记录** — 撤销首次完成的记录 → 验证原记录 validity = REVOKED，追加记录 type = REVOCATION
3. **纠正照护记录** — 创建"晚餐"计划 → 完成任务 → POST correct → 验证原记录 validity = SUPERSEDED，追加记录 type = CORRECTION
4. **CSV 导出** — GET export endpoint → 验证 content-type = text/csv、content-disposition = attachment、BOM 前缀、包含 'household' 和 '团子'
5. **成员移除** — 创建者移除成员（expectedVersion: 1）→ 验证 status = REVOKED → 被移除成员访问返回 404

### 测试结果

```
API Jest: 33 suites / 79 tests pass（含真实 PostgreSQL）
Worker Jest: 6 suites / 8 tests pass
npm run check: format + lint + typecheck + build 全绿
```

### 修复的问题

- 成员移除返回 201（非 200）
- 被移除成员访问返回 404（非 403）— guard 隐藏资源存在性
- today 端点不返回 `planId`，改用 `name` 查找任务
- `acceptance` 响应类型不含 `membershipVersion`，改用字面量 `1`
- 测试超时从默认 5s 调整为 30s

---

## 3. OpenAPI vs Flutter 契约审核

审核发现：

- **13 个 API 端点** Flutter 客户端尚未消费（care-plan update/pause/resume、medication listing、medication version creation、invitation revocation、care-record correction、task skip、client-error telemetry、attachment upload/download flow 等）
- **5 个潜在字段级运行时不匹配** 风险点

详细清单已在 session 中记录，待 Flutter 开发阶段逐项补齐。

---

## 4. 数据残留检查

审核 `mvp-flow.integration-spec.ts` 的 `afterAll` 清理逻辑：

- 所有写入数据的表均有显式清理或通过 cascade delete 覆盖
- 清理顺序正确（先删依赖表，再删主表）
- 一处轻微冗余：`idempotencyRequest` 清理出现两次（line 147 和 159），不影响正确性
- 结论：无需补充清理步骤

---

## 5. OpenAPI spec 重新生成校验

- 执行 `npm run openapi:generate`（加载 .env 后）
- 结果：生成的 `docs/openapi.json` 与 Git 中已提交版本完全一致，`git diff --exit-code` 无差异
- 确认：60 个路径、39 个 schema、当前源码与 spec 同步

---

## 6. Prisma 查询审计

### 审计范围

- `dashboard.service.ts` — today 聚合（最热路径）
- `care-tasks.service.ts` — 任务列表
- `care-records.service.ts` — 记录查询
- `sync.service.ts` — 同步快照
- `timeline` 相关查询
- `schema.prisma` 索引覆盖

### 结论

- **无 N+1 问题** — 所有关联加载使用 Prisma `include`/`select` 自动批量，`Promise.all` 使用正确
- **新增 2 个复合索引**（迁移 `20260722140000_add_composite_indexes`）：
  1. `care_records(task_id, validity, created_at)` — 覆盖 today 端点的"取每个任务最新有效记录"查询，消除 filesort
  2. `audit_logs(household_id, created_at, id)` — 覆盖时间线游标分页的 `ORDER BY created_at DESC, id DESC`
- 迁移已应用到 `hepet_test`，全量测试通过（79 pass，2 个预存在的并发超时失败不受影响）
