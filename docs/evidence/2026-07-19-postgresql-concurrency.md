# PostgreSQL空库迁移、幂等与高风险并发验证报告

验证日期：2026-07-19
验证范围：G0-05、SP-02、G2-08、G6-02、G9-04
结果：通过

## 环境

- Ubuntu WSL 22.04（Jammy）
- PostgreSQL 17.10，来自PostgreSQL官方PGDG仓库
- Node.js 24 / Prisma 6.19.3 / Jest 29.7.0
- 数据库为专用本地测试空库，不含生产数据

## 空库迁移

使用仓库内`packages/database/prisma/migrations`对空数据库执行：

```text
npm run db:validate
npm run db:migrate
npx prisma migrate status --schema packages/database/prisma/schema.prisma
```

验证结果：

- `20260718090000_initial`完成；
- `20260718213000_external_identities`完成；
- Prisma报告`Database schema is up to date`；
- public Schema包含32张表；
- `care_records_one_valid_primary_completion_per_task`部分唯一索引存在，条件仅覆盖有效的`COMPLETION`和`CORRECTION`主记录。

## 50并发高风险完成

执行命令：

```text
RUN_DATABASE_INTEGRATION=1 npm run test:integration --workspace @hepet/api
```

测试使用50个不同`requestId`同时完成同一个HIGH风险用药任务，并严格断言：

- 恰好1个请求成功；
- 恰好49个请求失败；
- 49个失败全部为HTTP 409与稳定错误码`TASK_ALREADY_COMPLETED`，不存在连接错误或未知内部错误被误计为通过；
- 数据库中恰好1条`COMPLETION + VALID`记录；
- 单次并发断言耗时约258～320毫秒。

## 100次同请求幂等重试

同一测试套件还使用完全相同的`requestId`、请求体和预期版本，并发调用普通任务完成100次。严格断言：

- 100次调用全部成功返回；
- 100个响应结构深相等，并引用同一个任务和照护记录；
- `idempotency_requests`恰好1行；
- `care_records`中有效主完成记录恰好1行；
- 对应`change_events`、`outbox_events`和`audit_logs`分别恰好1行；
- 单次并发断言耗时约151毫秒。

这验证了“客户端因超时重复提交同一请求”与“多名成员使用不同请求竞争完成”两种独立场景。

## 全量回归

在`RUN_DATABASE_INTEGRATION=1`下执行`npm run check`：

- 格式检查通过；
- ESLint通过；
- 全Workspace TypeScript类型检查通过；
- API：后续加入真实AppModule纵向HTTP流程后重新执行，33个测试suite、75项测试全部通过；
- Worker：6个测试suite、8项测试全部通过；
- Domain、Database、API和Worker构建全部通过。

测试退出后，`users`、`households`、`care_tasks`、`care_records`、`idempotency_requests`、`change_events`和`outbox_events`均为0行，证明测试数据清理完成，可重复执行。

## 尚未覆盖

本报告只证明本机真实PostgreSQL的迁移、约束和并发行为。Hosted CI复现、云RDS性能、staging k6、云PITR和故障切换仍需独立验收，不能从本报告推断为完成。
