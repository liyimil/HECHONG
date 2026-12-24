# 2026-08-07 移动端照护记录纠正

## 结论

- Flutter今日页已消费`POST /v1/households/{householdId}/care-records/{recordId}/correct`，已完成任务的“原记录有误”入口可分流为“纠正完成时间”或“撤销原完成记录”。
- 纠正请求携带确定性的UUID `requestId`、当前`expectedTaskVersion`、UTC `performedAt`、`WRONG_TIME`和`APP`；同一业务输入重试会复用相同幂等键。
- 服务端在受保护的记录更新竞态输掉后会二次查询同`requestId`/hash的已提交响应；不会把成功的并发重试误报为`RECORD_NOT_VALID`。
- 成功响应会立即更新Riverpod内存状态和Drift缓存；两层均以任务版本单调合并，过期刷新、宠物筛选交错或延迟HTTP响应不会覆盖较新任务。Drift分别持久化最新执行和主完成记录，断网重载不会丢失额外执行。
- 今日响应保留`latestRecord`的“最新有效执行”语义，另返回`primaryRecord`作为纠正/撤销目标；额外执行不再遮蔽主完成记录，也不会从任务级界面消失。
- 纠正时间按家庭IANA时区选择并转换为UTC；客户端拒绝未来时间和与原记录相同的家庭墙上分钟，API以`CARE_RECORD_TIME_IN_FUTURE`拒绝未来时间。
- 时间纠正保留原执行人，执行纠正的管理员单独写入审计；原记录标为`SUPERSEDED`，新记录类型为`CORRECTION`。
- 审计列表按追加记录ID关联`CARE_RECORD_CORRECTED`/`CARE_RECORD_REVOKED`，分别标注执行人与纠正/撤销操作人。`WRONG_ACTOR`需显式传`performedByUserId`并验证为家庭活跃成员，审计操作人仍为管理员。
- 当前OpenAPI共65个操作，Flutter消费53个，剩余12个；其中2个不应由移动端消费，10个是客户端候选。

## 自动化验证

| 检查 | 结果 |
| --- | --- |
| `flutter analyze --no-pub` | 通过，0问题 |
| `flutter test --no-pub` | 33/33通过，包含v1→v2缓存迁移、审计归因、主记录/额外执行离线分离及版本竞态 |
| `flutter test integration_test/core_flow_test.dart -d emulator-5554` | Android 16/API 36模拟器2/2通过 |
| `npm run check` | 通过；API 36个suite中33个通过、3个按环境条件跳过，91项通过、4项跳过、95项总计；Worker 20/20 |
| 真实PostgreSQL纠正竞态 | 双Prisma客户端、双事务同时越过首次查询，`1/1`通过；两个响应相同且record/idempotency/change/audit/outbox均仅1套 |
| 真实AppModule HTTP纵向流程 | `1/1`通过，包含revoke/correct及后续业务链 |

Flutter新增测试覆盖纠正请求字段、确定性幂等键、无有效完成记录时拒绝发送、响应写入Drift、过期刷新/筛选/延迟响应的版本单调性、额外执行后仍以主记录纠正、在线缓存后断网重载仍分别保留最新额外执行与主完成记录、审计操作人归因，以及家庭墙上时间转UTC和同分钟判断。v1→v2真实缓存迁移用例断言升级后保留既有任务，并新增可空的最新记录类型与主记录ID/类型/执行人/执行时间列。API测试覆盖未来时间拒绝、`WRONG_ACTOR`成员校验、原执行人/管理员审计分离及并发输家回查。

Android核心流程使用家庭`Asia/Shanghai`：先完成一条模拟为昨日执行的任务，再从任务详情选择“纠正完成时间”，将日期改为家庭今天并确认。测试断言`expectedTaskVersion=2`、`reasonCode=WRONG_TIME`、`source=APP`，纠正时间不是原时间且不晚于当前UTC，页面进度仍为`今天已完成 1/1`。

## 证据边界

- Flutter集成测试运行真实路由、Riverpod控制器、Repository、Dio和内存Drift，但HTTP响应来自测试内假后端；它证明客户端编排与UI，不证明移动端已连接真实API。
- 本轮Android结果来自Android 16/API 36模拟器，不是真实设备、厂商系统、staging或正式签名包。
- `npm run check`中的3个数据库集成suite内共4项test按环境条件跳过；本轮已单独将新纠正竞态和MVP HTTP流程连接真实PostgreSQL复验，既有50/100完成并发全量仍以历史Ubuntu/Hosted证据为准。
- 本轮尚无对应Hosted CI结果，也没有新增真机、弱网、推送或staging证据。
