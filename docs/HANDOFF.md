# 和宠 MVP——AI 完整交接文档

更新时间：2026-12-25

仓库：`C:\Users\asus\Desktop\github\和宠`

交接对象：下一位继续实施、验证和发布“和宠”MVP的AI或工程师

### 2026-12-25 提醒监控和重试

第8个迁移 `20261225020000_notification_retry_at` 为重试单独保存 `retry_at`，平台调用失败不再覆盖原计划 `scheduled_at`。旧版本已经覆盖的时间无法追溯。新旧 Worker 不可混跑：旧版不识别退避时间。部署时按下一节停写并依次应用第6～8个迁移。第8个迁移为照护记录创建时间添加索引，供近24小时有效主记录和重复记录统计使用。接口拦截次数单独计数，不代表重复写入。

在 Grafana 导入 `deploy/grafana-hepet.json`，选择仅抓取目标环境的 Prometheus 数据源。抓取 `/v1/internal/metrics` 需通过私有网络及 `x-internal-admin-secret` 请求头认证，密钥不要写入面板或仓库。规则见 `deploy/prometheus-alerts.yml`。多个 API 副本共用数据库，积压量取 max 而非累加。延迟按近15分钟已发送记录的原定时间到服务端写入推送成功回执计算，包含退避时间；每个提醒行计一次，不是设备送达时间。没有成功样本时面板不显示 P95。失败总数包含结果不明项，排查时不要相加。

### 2026-12-25 提醒投递恢复

部署时先停止旧 Worker 并等待正在发送的批次退出，应用第6个迁移 `20261225010000_notification_claim`，重新生成 Prisma Client，更新 API 后再启动新版 Worker。不可在旧 Worker 仍运行时启用超时回收。领取超过60秒未发送的提醒会重新调度；超过60秒仍处于 SENDING 的提醒会标记为 FAILED / DELIVERY_UNKNOWN，需核实平台回执，不可直接批量重发。双 Worker 测试使用真实 PostgreSQL 和模拟推送，不代表手机实际送达。

### 2026-12-24 单次任务调整

家庭创建者和管理员从今日任务的“更多任务操作”选择“调整本次时间”或“取消本次任务”。时间选择限当天未来时刻，按家庭时区换算并保留窗口时长。客户端按任务、版本和目标时间生成幂等键。服务端仅接受无记录且仍可执行的实例。

部署时协调 API 和 Worker 停写后应用 `20261224030000_task_original_slot`，再启动新版进程。原始计划时间从首次改期审计回填，新增唯一索引用于阻止滚动生成重建旧时段。若旧库存在重复原时段，迁移会回滚，需逐条核对历史任务和记录。当前验证覆盖独立空库迁移和真实 HTTP 改期、重试、去重与取消。PostgreSQL 临时表演练验证两次改期后回填最初时段、普通任务保留原时间、重复原时段触发唯一约束。实际存量库仍需部署前核对。

Worker 每 20 秒扫描近期变更，每 6 小时全量重建提醒。改期和取消在同一事务中撤销旧待发通知。新提醒携带任务版本，投递和稍后提醒都会核对版本。版本校验覆盖新版调度器生成的通知。

本机本轮检查发现 Android Studio 和 JDK 可用，原 Android SDK 路径缺少平台工具及许可证记录。SDK 管理器可读取 API 36 安装清单。下文 Android 构建和模拟器结果均为历史证据，本轮新增操作待设备验证。

当前结论：**代码候选版已完成大量本机自动化验证，但尚未满足公开测试/发布的全部外部门禁。**

---

## 0. 接手后先做什么

不要先改代码。按以下顺序建立上下文：

1. 阅读本文件。
2. 阅读[任务与配置清单](./TASK_CHECKLIST.md)，确认已完成、部分完成和未完成项。
3. 阅读[实施计划](./IMPLEMENTATION_PLAN.md)、[架构文档](./ARCHITECTURE.md)、[技术选型](./TECHNOLOGY_SELECTION.md)。这三份文档是目标和技术边界的最高优先级本地依据。
4. 阅读[实施状态](./IMPLEMENTATION_STATUS.md)与[发布验收记录](./RELEASE_ACCEPTANCE.md)，不得把源码存在或模拟器通过写成真机/生产通过。
5. 执行以下只读命令确认工作区和外部状态：

```powershell
Set-Location 'C:\Users\asus\Desktop\github\和宠'
git status --short
git log -5 --oneline --decorate
git remote -v
node --version
npm --version
```

6. 若工作区有未提交变更，先审阅差异，不得覆盖或重置用户/前任AI的工作。
7. 从本文件第12节的“推荐接手顺序”继续，不要重复已经有强证据的工作。

预期交接状态是：`main`分支跟踪`origin/main`，远端为`https://github.com/liyimil/HECHONG.git`；若实际状态不同，以命令输出为准。

---

## 1. 产品目标与不可偏离的边界

“和宠”是多人养宠家庭的实时照护协作工具，核心只解决：

1. 今天还有什么没做？
2. 刚才是谁做的？
3. 这件事会不会被重复做？

MVP必须形成以下真实闭环：

- 手机号登录，创建家庭和宠物；
- 创建喂食、遛狗、换水、清理猫砂和用药计划；
- 今日页一键完成，并在家庭成员间增量同步；
- 通知未完成任务，完成后停止本轮提醒；
- 高风险用药在并发、重试、离线条件下不能自动产生第二次有效完成；
- 最近30天时间线、基础CSV导出、账号注销；
- Android优先真机验收，iOS持续可构建；
- 最终能交给30个真实家庭连续测试14天。

明确非目标：社区、商城、AI诊断、保险、GPS、智能硬件、上门服务撮合、复杂记账和宠物内容流。不要为了“完善产品”引入这些能力。

完成标准不是页面存在，而是真实设备、真实网络、真实并发和真实外部服务满足文档验收条件。

---

## 2. 技术架构与代码地图

### 2.1 技术路线

```text
Flutter 3.44.6 / Dart 3.12.2
  Riverpod + GoRouter + Dio + Drift + Socket.IO client
  Android优先；iOS工程持续维护
        ↓ REST / OpenAPI + Socket轻量提示
Node.js 24 LTS + NestJS 11 模块化单体
        ↓
PostgreSQL 17 + Prisma 6（最终事实来源、事务、约束、Outbox）
Redis协议服务 + BullMQ 5（延迟任务、重试、通知和后台作业）
        ↓
JPush / APNs / Android厂商通道
阿里云ECS、RDS、Tair、OSS、SLS（计划中的生产环境，尚未创建）
```

不使用MySQL的原因不是“不支持”，而是既定架构已经依赖PostgreSQL的事务、部分唯一索引、`timestamptz`、数组/JSON和并发约束；改主数据库必须新增ADR和迁移方案。Redis已经纳入架构，但不能代替PostgreSQL保存任务最终状态，也不能用Redis锁代替高风险数据库条件更新。

### 2.2 仓库结构

| 路径 | 作用 |
| --- | --- |
| `apps/mobile` | Flutter Android/iOS客户端 |
| `apps/api` | NestJS REST、认证、家庭、任务、同步、权益等模块 |
| `apps/worker` | BullMQ通知调度/投递、数据保留、删除和对象清理 |
| `packages/database` | Prisma Schema、迁移、数据库模块 |
| `packages/domain` | 服务端共享领域类型/计划基础 |
| `.github/workflows` | CI与备份恢复演练工作流 |
| `deploy` | Prometheus告警、S3生命周期、产品验证SQL |
| `tests/load` | k6性能测试脚本 |
| `docs/evidence` | 已执行验证的证据记录 |

### 2.3 API模块

已存在并装入`AppModule`：

- `auth`：短信、Access/Refresh Token、微信、Apple、身份绑定；
- `households`、`members`、`invitations`、`pets`；
- `care-plans`、`care-tasks`、`care-records`、`medications`；
- `dashboard`：今日聚合与时间线；
- `sync`、`realtime`：游标增量、快照和Socket提示；
- `notifications`、`devices`；
- `entitlements`、`purchases`、`exports`；
- `account`、`attachments`、`analytics`；
- `feature-flags`、`security`、`observability`。

服务端使用`/v1`前缀、统一错误体、请求ID、ValidationPipe、Helmet、CORS和生产HTTPS强制。PostgreSQL是最终状态来源；ChangeEvent用于可恢复增量同步，Outbox用于异步副作用。

---

## 3. 已完成的主要工作

详细逐ID状态见[任务与配置清单](./TASK_CHECKLIST.md)。这里记录已经做过的工程工作，避免下一位重复实施。

### 3.1 G0 工程基线

- 初始化Monorepo、NestJS API/Worker、Flutter双端和Prisma工程。
- 固定Node 24、npm 11、PostgreSQL 17、Prisma 6和锁文件。
- 建立Docker Compose PostgreSQL 17/Redis 8定义、`.env.example`和环境快速失败校验。
- 建立`/v1`、OpenAPI生成及版本控制文件`docs/openapi.json`。
- 建立GitHub Actions：Node检查、真实PostgreSQL迁移/集成测试、Android模拟器集成测试与APK构建、macOS iOS无签名构建。
- 建立请求ID、结构化日志白名单、指标、功能开关、内部管理员密钥和审计。
- 建立本地Git基线；历史提交至少包含：
  - `40ad3e5 feat: establish Hepet MVP baseline`
  - `144f2d6 docs: update handoff after baseline commit`
  - `c4d450b ci: build database package before integration tests`
  - `3c248eb ci: build all internal API packages`
- Git远端已配置并推送；已提交基线中，PR [#1](https://github.com/liyimil/HECHONG/pull/1)在提交`4f17984`上的`pull_request`运行[#31060694287](https://github.com/liyimil/HECHONG/actions/runs/31060694287)中Node、Android和iOS三项全绿。本轮照护记录纠正变更目前只有本机验证，尚无对应Hosted CI证据。
- `main`已启用严格Required Checks：`node`、`flutter-android`、`flutter-ios`；管理员同样受保护，强推和分支删除已禁用。

### 3.2 G1 账号、家庭、宠物

- 短信验证码挑战：5分钟、一次性、防枚举、手机号/IP/挑战限流。
- 短Access Token、Refresh Token旋转、重放后设备撤销。
- 设备管理、推送标识加密存储、设备撤销。
- 隐私同意版本、撤回入口；第三方SDK延迟初始化。
- 创建家庭与CREATOR Membership同事务；宠物增删改与默认头像。
- Flutter新用户引导与受邀加入路径。
- 微信OAuth服务端换码/校验、账号绑定冲突保护、客户端入口和手机号回退。
- Sign in with Apple JWS/nonce/code exchange、隐藏邮箱subject身份、绑定和加密provider refresh token。
- 微信、Apple真实平台凭据与真机授权尚未验收。

### 3.3 G2 计划、任务和记录

- CarePlan/CareTask/CareRecord、风险等级、负责人模式和时区模型。
- 日固定、时间窗口、周、月、单次、结束日期；未来14天生成。
- 月底、闰年、幂等生成，修改/暂停/恢复只重建未来未触碰任务；Flutter计划管理页已消费列表与更新端点。
- 完成、跳过、撤销、纠正和额外执行；版本、审计、ChangeEvent和Outbox同事务。Flutter今日页已消费纠正端点，可按家庭时区纠正完成时间并保留原记录与原执行人；纠正管理员单独记入审计。
- 服务端幂等键`(user_id, request_id)`和任务实例唯一约束。
- 高风险任务条件更新和数据库部分唯一索引；没有通用`force=true`绕过口。

### 3.4 G3 移动端今日和时间线

- 四Tab：今日、时间线、宠物、我的。
- 今日聚合、宠物筛选、进度、紧急任务、最近动态、任务责任与状态图文；`latestRecord`保留最新执行语义，`primaryRecord`单独驱动纠正/撤销。
- 普通成员可在5秒提示中撤销本人刚完成的非高风险任务（服务端按创建时间限10秒，含网络余量）；高风险任务、历史撤销及纠正由管理员或创建者处理。接口重试复用请求标识，客户端按响应恢复状态及版本，不能用完成前的旧状态覆盖已逾期任务。
- 时间线稳定游标和30天/永久历史权益显示。
- 计划配置UI支持模板、日/周/月/单次、时间窗口、负责人和提醒偏移；今日页可进入管理页编辑并暂停/恢复现有计划。
- Drift缓存最近7天、持久离线队列、加载/错误/空状态；最新执行与主完成记录分别持久化，断网仍保留额外执行；缓存和控制器均以任务版本单调合并，过期刷新/响应不会降级较新状态。
- 系统深色/高对比主题、44pt点击区、Semantics和大字体测试。
- 真机100ms反馈、双端读屏和对比度仍需人工设备验收。

### 3.5 G4 家庭协作和同步

- 邀请使用高熵Token和HMAC摘要；六位码、24小时过期、使用次数和限流。
  - 部署新版 API 前应用 `20261224040000_redact_invitation_replays`，清除旧邀请创建请求幂等缓存中的明文令牌和邀请码。旧请求重放返回 410，需要用新请求创建邀请；迁移不会撤销已发出的邀请。新请求通过随机 nonce 和服务端密钥重建凭据。
- 邀请预览只返回家庭名、宠物公开信息和角色；二维码仅编码邀请链接。
- 创建者、管理员、成员、只读角色；成员改角色、移除后立即拒绝新请求。
- 全体、单人、多人候选、主备负责人。
- 家庭`change_seq`、ChangeEvent游标增量、过期游标快照。
- Socket.IO只发送家庭变更游标提示，不传医疗备注或完整业务数据。
- 客户端前台恢复、写后、Socket后按持久游标补齐；可靠性不依赖Socket补发。
- 两账号双真机3秒P95仍需staging和设备。

### 3.6 G5 通知闭环

- 首条计划后才申请通知权限，首次启动不申请。
- JPush设备注册、令牌更新/失效、Notification去重键。
- 计划级提前、到期、逾期和管理员升级提醒。
- Outbox→BullMQ，Worker崩溃/重启恢复和未来24小时通知重建。
- 任务完成事务取消未发送通知；Worker发送前再次检查任务、权限、偏好和去重。
- 同分钟普通通知合并；用药不合并。
- Android/iOS快捷动作：普通完成、稍后10分钟；高风险进入App确认。
- 家庭/宠物/任务类型通知偏好。
- 真实JPush、厂商通道、APNs和TestFlight未验收。

### 3.7 G6 用药安全与离线

- Medication不可变版本、剂量/单位/给药途径和任务快照。
- 50个不同请求同时完成一个高风险任务：真实PostgreSQL仅1个成功、49个稳定409，只有1条有效记录。
- 100次相同`requestId`并发重试：返回同一业务结果，幂等行、记录、ChangeEvent、Outbox和AuditLog各1条。
- 已完成冲突返回原执行人和时间；额外执行要求管理员确认和原因，不覆盖主事实。
- 中低风险追加记录与任务主状态分离。
- Drift队列状态：PENDING/SYNCING/SYNCED/CONFLICT/FAILED；杀进程后保留原requestId。
- 高风险离线显示“未与家庭同步”，冲突页并列服务端事实与本地操作，不自动制造第二次有效用药。
- 成员权限收回后清缓存并拒绝离线补交。

### 3.8 G7 权益、导出和生命周期

- Product/Purchase/Entitlement和服务端权益上限。
- 免费版宠物、成员、计划、历史、药物限制；旧客户端也不能绕过。
- 权益到期只限制新增高级能力，不锁已有历史。
- 内部限时测试赋权，可让封测不依赖真实支付。
- StoreKit 2购买/恢复客户端、JWS服务端验签和先验签后完成交易顺序。
- Android支付ADR明确封测不接假支付，提审前按渠道实现PaymentProvider。
- CSV导出、宠物/家庭删除、账号注销和设备撤销。
- 阿里云短信适配器骨架已完成（原生 fetch + Dysmsapi RPC，6 单测通过），production 下有凭据自动启用。
- StoreKit沙盒、退款和真实商品尚未验收。

### 3.9 G8 安全、合规和可观测性

- production强制HTTPS、Helmet安全头、代理跳数和CORS白名单。
- 家庭资源授权边界、验证码/邀请限流和安全事件。
- 私有S3接口、类型/大小限制、限时签名流程。
- 第三方SDK清单和同意后初始化。
- 固定枚举产品埋点和客户端错误白名单，不接受自由文本、药名或附件内容。
- Prometheus指标：API、同步、通知、重复率、队列积压；告警规则与运维手册。
- 数据保留策略、Worker清理、账户/家庭异步删除。
- PostgreSQL 17逻辑备份已恢复至隔离库，Schema、32张表、关系、所有权和应用角色通过，测得RTO 0.310秒。
- 正式域名、真实Bucket、告警到人、云RDS PITR、staging/production隔离未验收。

### 3.10 G9 质量和封测准备

- Flutter核心流程共有2条集成测试；既有提交曾在Android 15 AOSP ATD通过，2026-08-07扩展纠正流程后在Android 16/API 36模拟器再次2/2通过，覆盖：
  - 登录后创建家庭、宠物、首条计划；今日页进度0/1→完成后1/1；把昨日错误完成时间纠正为家庭今天，任务仍保持完成；生成邀请二维码/家庭码；
  - 受邀用户预览家庭/宠物、接受邀请并进入今日页。
- 集成测试发现并修复邀请AlertDialog中`QrImageView` intrinsic layout崩溃，二维码固定为180×180。
- 新增真实PostgreSQL的API纵向HTTP集成测试，覆盖两账号短信登录、家庭、宠物、计划、今日、幂等完成、时间线、邀请预览/加入、ChangeEvent增量同步、任务跳过、记录撤销/纠正、CSV导出和成员移除；截至2026-07-26全量为35 suites / 87 tests pass。
- Worker测试增强：新增通知投递重试/幂等（3项）、删除处理器账号/家庭/阻塞/幂等（3项）、对象清理S3删除/容错/未配置/幂等（4项）、数据保留边界（2项），共7 suite / 22 tests。
- Sync快照修复：`snapshot()`中careTask的records查询增加`take: 50`上限并按`createdAt`降序，防止44天窗口内无界记录加载。
- k6脚本、封测招募/指引/反馈工具包、审核清单和产品验证SQL已准备。
- Android厂商真机、iOS设备、弱网、staging性能、审核材料和30户14天真实测试仍未执行。

---

## 4. Android专项工作与当前制品

### 4.1 已做的构建修复

- Android：AGP 8.11.1、Gradle 8.13、Kotlin 2.2.20；构建基线为JDK 17，本机Android Studio内置JBR 21也已完成Debug构建。
- compile/target SDK 36，min SDK 24；NDK 28.2.13676358，CMake 3.22.1。
- 稳定`applicationId`为`com.hepet.hepet`，解决可空ID不能作为Manifest placeholder的问题。
- 固定`integration_test`带来的动态AndroidX依赖：runner 1.6.2、rules 1.6.1、espresso-core 3.6.1；普通APK已通过Gradle离线构建。
- JPush 6.1.0曾合入定位、后台定位、电话状态、查询全部应用和旧存储权限；主Manifest已显式移除，CI会检查最终APK。
- Release构建缺任一签名环境变量会快速失败，不会意外生成未签名“正式包”。

### 4.2 本地Debug APK证据

| 项目 | 值 |
| --- | --- |
| 路径 | `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`（已被Git忽略） |
| 大小 | 199,246,268 bytes（2026-08-05计划管理变更后Debug构建） |
| SHA-256 | `639083BF8443BA8D8A34D627BC47B44976EC13D2245E07BBF5567BA8CE53795D` |
| 包名 | `com.hepet.hepet` |
| 版本 | `1.0.0` / versionCode 1 |
| SDK | min 24，compile/target 36 |
| 签名 | Android Debug证书；APK Signature Scheme v2通过 |
| 禁止权限 | 定位、电话状态、全应用查询、读写旧外部存储均不存在 |

2026-07-26已通过`adb install -r`安装到Android 16/API 36模拟器并进入今日页。模拟器处于UTC时区时，家庭`Asia/Shanghai`的计划正确显示`08:00–09:00`；今日页通过真实API跳过任务后显示`已跳过`，时间线显示对应跳过事件。实际停止并重启API验证Socket恢复，logcat无`WebSocketConnectionClosed`、Flutter或崩溃错误。该结果不替代厂商真机验收。

这只是本地调试证据，不是可发布制品。正式包需要产品方签名、正式API URL、真实JPush AppKey、微信配置和生产开关。

### 4.3 工具链风险

`jpush_flutter 3.4.7`的Android脚本仍使用废弃的`jcenter()`；Gradle 9会失败。Flutter 3.44.6也警告未来不支持Gradle 8.13。升级工具链前应先升级/替换JPush插件，或把维护后的插件作为可复现源码纳入仓库。不得修改本机Pub缓存当成正式修复。

---

## 5. 当前自动化证据

2026-12-24复验 Node、PostgreSQL 和 Flutter。Android 模拟器记录来自 2026-08-07，Debug APK 构建记录来自 2026-08-05。

| 检查 | 结果 |
| --- | --- |
| `RUN_DATABASE_INTEGRATION=1 npm run check` | 2026-12-24独立PostgreSQL 17.10全量通过 |
| `npm run check` | 格式、lint、类型、测试与构建通过 |
| API Jest | 36个套件共105项通过，含真实数据库并发和 HTTP 单次任务改期与取消 |
| PostgreSQL本轮定向 | 双真实事务同`requestId`纠正竞态`1/1`通过，只产生1套record/idempotency/change/audit/outbox；真实AppModule HTTP纵向流程`1/1`通过 |
| Worker Jest | 7个suite / 31项测试通过；覆盖过期领取恢复、撤销后提醒恢复、批次投递前重检与重试、通知幂等、删除处理、对象清理和数据保留。推送服务已接收的消息无法保证撤回。 |
| Node格式/lint/typecheck/build | 全部通过 |
| Flutter analyze | 2026-12-24使用固定Flutter 3.44.6执行，0问题 |
| Flutter test | 56/56通过；覆盖纠正请求/幂等键、审计操作人、主记录/额外执行在线及离线分离、刷新/筛选/版本竞态、Drift单调写入、家庭时区、v1→v3缓存迁移、用药确认、跨日离线、权限失效与响应丢失重试、空增量补交、分页中断、重连、家庭切换及等待响应时中断后重开 SQLite。取消补交仅取消尚未重试的本机队列项，原请求可能已被服务端接收，须联网核实。 |
| Android `integration_test` | Android 16/API 36模拟器2/2通过；第一条覆盖完成后纠正时间，HTTP响应由测试假后端提供 |
| PostgreSQL迁移 | 17.10空库执行8个迁移；原7迁移库升级及空库迁移后均与 Prisma 模型一致 |
| PostgreSQL测试清理 | users/households/tasks/records/idempotency/outbox/challenges均恢复为0 |
| API/Worker依赖冒烟 | 连接PostgreSQL 17和隔离Redis DB15；健康、401、BullMQ初始化通过 |
| Redis冒烟清理 | DB15当前0键 |
| 备份恢复 | 隔离库恢复成功，RTO 0.310秒 |

证据文件：

- [Android集成测试](./evidence/2026-07-19-android-integration.md)
- [PostgreSQL并发](./evidence/2026-07-19-postgresql-concurrency.md)
- [API纵向HTTP流程](./evidence/2026-07-19-api-http-flow.md)
- [API/Worker真实依赖冒烟](./evidence/2026-07-19-runtime-smoke.md)
- [PostgreSQL备份恢复](./evidence/2026-07-19-backup-restore.md)
- [Hosted Node/Android/iOS CI](./evidence/2026-07-22-hosted-ci.md)
- [集成测试增强 & SMS适配器](./evidence/2026-07-22-integration-enhancement.md)
- [Android家庭时区修复与主工作树质量门禁](./evidence/2026-07-26-android-timezone-and-quality-gates.md)
- [移动端计划管理与Android构建](./evidence/2026-08-05-mobile-plan-management.md)
- [PR CI与main分支保护](./evidence/2026-08-05-pr-ci-and-branch-protection.md)
- [OpenAPI请求契约与移动端消费复审](./evidence/2026-08-06-openapi-request-contracts.md)
- [移动端照护记录纠正](./evidence/2026-08-07-mobile-care-record-correction.md)

尚无以下证据：iOS正式签名/真机/TestFlight、真实JPush/APNs、厂商真机、StoreKit沙盒、staging性能、云PITR和真实封测。macOS Hosted Runner上的iOS无签名Debug构建已有成功证据。

---

## 6. 本机环境与数据状态

### 6.1 已安装/已存在

| 项目 | 当前状态 |
| --- | --- |
| 操作系统 | Windows，WSL发行版名为`Ubuntu` |
| Node | v24.15.0 |
| npm | 11.12.1 |
| Java | Android Studio内置OpenJDK 21.0.10；项目CI构建基线仍为JDK 17 |
| Flutter | `.tooling/flutter`内3.44.6，Dart 3.12.2；当前新PowerShell未自动加入PATH |
| Android Studio | `C:\Program Files\Android\Android Studio`；建议打开`H:\apps\mobile`以规避中文路径分析器问题，Flutter SDK设为`H:\.tooling\flutter` |
| Android SDK | `C:\Users\asus\AppData\Local\Android\Sdk`，API 36平台、Build Tools和模拟器可用 |
| Android AVD | `hepet_avd`，Pixel 7 / Android 16 / API 36 Google APIs x86_64；另有既有ATD测试证据 |
| PostgreSQL | WSL PostgreSQL 17.10，测试库`hepet_test`可用 |
| Redis | 项目预览Docker容器`hepet-android-preview-redis-1`运行8.8.0，映射本机6379且健康 |
| Git | 当前主工作树分支`agent/actions-node24`跟踪远端同名分支；另有`codex/android-preview`隔离工作树 |

### 6.2 Redis红线

当前项目预览使用Docker Redis 8.8.0，容器名为`hepet-android-preview-redis-1`，映射本机6379。2026-07-19证据中记录的WSL Redis 6.0.16和DB0的86个未知键属于历史环境；WSL软件包现为8.8.0且未发现独立Redis进程，但其磁盘数据没有被本轮删除。

**禁止下一位AI对任何未确认归属的Redis执行`FLUSHALL`/`FLUSHDB`或删除历史WSL数据目录。** 项目测试使用专用Docker Compose项目、隔离逻辑库或专用容器，并在操作前核对容器名与Compose工作区。

### 6.3 Git与忽略文件

以下内容有意不进入Git：

- `.env`及其他真实环境文件；
- `.tooling`中的Flutter和缓存；系统Android SDK/AVD位于用户Local AppData，也不进入Git；
- `.appmanager`本机工具配置；
- `node_modules`、Flutter/Gradle构建目录；
- APK；
- `apps/mobile/android/local.properties`；
- keystore、证书和平台密钥（当前仓库也没有这些文件）。

不得运行`git reset --hard`、清理用户文件或把上述目录强行加入版本控制。

---

## 7. 配置盘点

完整逐变量清单在[任务与配置清单](./TASK_CHECKLIST.md)。本节给出交接摘要。

### 7.1 本地`.env`已经有的配置

本地`.env`存在且被Git忽略。只记录键名，不在文档写值：

```text
NODE_ENV
API_HOST
API_PORT
DATABASE_URL
REDIS_URL
JWT_ACCESS_SECRET
JWT_REFRESH_SECRET
SMS_CODE_SECRET
INVITATION_TOKEN_SECRET
PUSH_TOKEN_SECRET
PUSH_TOKEN_ENCRYPTION_KEY
INTERNAL_ADMIN_SECRET
RATE_LIMIT_SECRET
TRUST_PROXY_HOPS
ALLOWED_ORIGINS
LOG_LEVEL
```

这些只证明本机开发/测试可启动，不是生产配置。

### 7.2 本地没有、生产必须补的服务端配置

- OAuth隔离密钥：`OAUTH_IDENTITY_SECRET`、`OAUTH_TOKEN_ENCRYPTION_KEY`；
- 微信：`WECHAT_APP_ID`、`WECHAT_APP_SECRET`；
- Apple登录：Client ID、Team ID、Key ID、P8私钥；
- JPush：`JPUSH_APP_KEY`、`JPUSH_MASTER_SECRET`；
- Apple IAP：Bundle ID、App ID、根证书路径，以及数据库Seed时使用的正式商品ID；
- S3/OSS：Endpoint、Region、Bucket、Access Key、Secret、路径风格；
- 生产数据库、Tair/Redis、正式域名、证书、告警和值守渠道；
- 生产短信Provider凭据。阿里云短信适配器骨架已实现（`apps/api/src/auth/aliyun-sms.provider.ts`），production下有凭据时自动启用；缺凭据时使用`UnconfiguredSmsProvider`明确失败。尚未用真实签名/模板冒烟。

`.env.example`中的值是占位模板，不是可用密钥。

### 7.3 移动端构建配置

| 配置 | 读取位置 | 当前状态 |
| --- | --- | --- |
| `HEPET_API_URL` | Dart define | 默认`http://10.0.2.2:3000/v1`，仅适合Android模拟器访问本机 |
| `HEPET_JPUSH_APP_KEY` | Dart define + Android构建环境变量 | 当前构建使用非生产占位值 |
| `HEPET_PRODUCTION` | Dart bool define | 正式包必须为true |
| `HEPET_WECHAT_APP_ID` | Dart define + iOS xcconfig | iOS当前`wechat-not-configured`占位 |
| `HEPET_WECHAT_UNIVERSAL_LINK` | Dart define | 未配置正式值 |
| `HEPET_ASSOCIATED_DOMAIN` | iOS xcconfig/entitlements | 当前`app.hepet.example`占位 |
| Android签名四变量 | Gradle环境变量 | 未配置；只有Debug签名 |
| Apple签名/Provisioning | Xcode/Apple Developer | 未配置 |

Android签名变量：

```text
HEPET_ANDROID_KEYSTORE_PATH
HEPET_ANDROID_KEYSTORE_PASSWORD
HEPET_ANDROID_KEY_ALIAS
HEPET_ANDROID_KEY_PASSWORD
```

### 7.4 CI、云和平台账号

当前托管状态：

- Git远端已配置为`liyimil/HECHONG`，Hosted Push和真实PR CI均有全绿记录；
- 当前工作流使用显式测试环境变量，不需要仓库CI secrets；
- `main`已配置严格Required Checks（`node`、`flutter-android`、`flutter-ios`）、管理员保护并禁止强推/删除；
- 阿里云ECS/RDS/Tair/OSS/SLS/KMS/域名/证书；
- 微信开放平台应用；
- Apple Developer/App Store Connect商品与测试账号；
- JPush应用和华为/小米/OPPO/vivo厂商通道；
- 正式Android签名；
- 正式短信签名、模板和密钥；
- 正式运营主体、客服邮箱/电话、律师审核文案和告警接收人。

---

## 8. 如何在当前机器复现

### 8.1 Node与数据库

不要把`.env`内容打印到聊天或日志。

```powershell
Set-Location 'C:\Users\asus\Desktop\github\和宠'
npm ci
npm run db:generate
npm run db:validate
npm run db:migrate
npm run check
```

执行真实PostgreSQL集成测试时，当前PowerShell可从已忽略的`.env`装载变量：

```powershell
Get-Content .env |
  Where-Object { $_ -match '^[A-Za-z_][A-Za-z0-9_]*=' } |
  ForEach-Object {
    $pair = $_ -split '=', 2
    $value = $pair[1].Trim().Trim('"').Trim("'")
    Set-Item -Path ("Env:" + $pair[0]) -Value $value
  }
$env:RUN_DATABASE_INTEGRATION='1'
npm run test:integration --workspace @hepet/api
npm run check
```

`test:integration`现在会同时运行：

- `care-tasks.concurrency.integration-spec.ts`；
- `mvp-flow.integration-spec.ts`。

测试完成后确认没有残留业务数据；不要删除不属于测试的数据库。

### 8.2 API与Worker本地启动

标准新环境优先使用Docker Compose：

```powershell
docker compose up -d
npm run db:migrate
npm run dev:api
# 另一个终端
npm run dev:worker
```

健康检查：`GET http://localhost:3000/v1/health`。非生产OpenAPI UI：`http://localhost:3000/docs`。

Docker Compose组合已于2026-07-23验证通过（Docker Desktop 4.83 + Compose v5.3.1，PostgreSQL 17-alpine + Redis 8-alpine 容器健康检查通过，down/up 可重复）。此前使用WSL PostgreSQL与既有Redis隔离DB15完成运行时冒烟。参考[运行证据](./evidence/2026-07-19-runtime-smoke.md)，不要改动Redis DB0。

### 8.3 Flutter与Android

当前仓库路径含中文，`local.properties`指向`H:`。先建立虚拟盘，再运行仓库内被忽略的Flutter：

```powershell
subst H: 'C:\Users\asus\Desktop\github\和宠'
$env:PUB_CACHE='H:\.tooling\pub-cache'
$env:ANDROID_HOME='H:\.tooling\android-sdk'
$env:ANDROID_SDK_ROOT=$env:ANDROID_HOME
$env:Path="H:\.tooling\flutter\bin;H:\.tooling\android-sdk\platform-tools;$env:Path"
Set-Location H:\apps\mobile
flutter --version
flutter pub get
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
```

Android Debug构建：

```powershell
$env:HEPET_JPUSH_APP_KEY='non-production-placeholder'
flutter build apk --debug
```

模拟器集成测试见[MOBILE_BUILD_RUNBOOK](./MOBILE_BUILD_RUNBOOK.md)和[Android证据](./evidence/2026-07-19-android-integration.md)。AVD为`hepet_ci_api35`。完成后停止模拟器并确认`adb devices`无残留。

### 8.4 iOS

Windows不能构建iOS。必须转到macOS/Xcode：

```bash
cd apps/mobile
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build ios --debug --no-codesign
```

随后配置Bundle ID、签名、Associated Domains、Sign in with Apple、APNs、微信Universal Link和StoreKit。详见[MOBILE_BUILD_RUNBOOK](./MOBILE_BUILD_RUNBOOK.md)、[OAuth手册](./OAUTH_RUNBOOK.md)和[Apple IAP手册](./APPLE-IAP-RUNBOOK.md)。

---

## 9. 测试文件与覆盖边界

### 9.1 Node

- 普通服务/规则测试位于`apps/api/src/**/*.spec.ts`和`apps/worker/src/**/*.spec.ts`。
- 应用壳e2e：`apps/api/test/app.e2e-spec.ts`。
- 真实数据库并发：`apps/api/src/care-tasks/care-tasks.concurrency.integration-spec.ts`。
- 真实HTTP纵向流程：`apps/api/test/mvp-flow.integration-spec.ts`。

纵向HTTP测试使用真实AppModule、ValidationPipe、Guard、Prisma和PostgreSQL，只替换短信发送Provider以捕获一次性验证码；它不替换业务Service。测试覆盖两用户协作、增量同步、任务跳过、记录撤销/纠正、CSV导出和成员移除，并按已知ID清理数据与新增限流桶。

### 9.2 Flutter

- 单元/Widget/Drift测试：`apps/mobile/test`；
- 核心流程集成：`apps/mobile/integration_test/core_flow_test.dart`。

Flutter集成测试使用真实路由、Riverpod控制器、Repository、Dio和内存Drift，只替换外部HTTP响应。因此它证明客户端编排与UI，不证明真实网络/真实API；服务端真实HTTP链路由上述Nest测试独立证明。最终仍需要移动端连接staging的真机端到端测试。

### 9.3 性能

`tests/load/mvp.js`包含今日页P95<2秒、完成接口P95<1秒和失败率<1%的k6阈值。2026-07-23本机预检：30秒300请求，P95=14.37ms（远低于2秒阈值），失败率0%，全部阈值通过。尚未对staging执行，不能标记G9-05完成。

---

## 10. 已知风险与禁止误判

1. **iOS只有无签名Hosted构建证据。** 这证明Xcode编译链路可用，不等于正式签名、真机、APNs或TestFlight通过。
2. **推送没有真机证据。** JPush适配层和测试存在不等于厂商通道可达。
3. **Debug APK不可发布。** 它使用Debug证书和占位AppKey。
4. **生产短信尚未真实冒烟。** 阿里云短信适配器骨架已实现（6个单测通过），但尚未用真实签名/模板/AccessKey发送验证码。
5. **云资源尚未创建。** 本地逻辑备份恢复不能替代RDS PITR和加密恢复。
6. **外部登录未联调。** 微信/Apple源码测试不能替代平台应用配置和真机授权。
7. **支付未验收。** StoreKit源码不能替代沙盒购买、恢复、退款和Server Notification。
8. **模拟器不是厂商真机。** Android ATD不能证明华为/小米/OPPO/vivo后台推送。
9. **自动可访问性测试不是人工读屏。** 双端VoiceOver/TalkBack和对比度仍需设备矩阵。
10. **不要扩成宠物健康大全。** 健康能力只服务协作，不增加AI诊断、社区、商城等非目标。
11. **不要升级基础工具链顺手修问题。** JPush、Gradle、Flutter升级需独立验证并重跑权限/真机矩阵。

---

## 11. 发布前仍然缺什么

以下都是完整目标的真实组成部分，不能因“需要外部资源”而从目标中删除：

1. staging独立PostgreSQL、Redis/Tair、私有OSS、HTTPS域名、密钥和部署；
2. 生产短信Provider和真实验证码冒烟；
3. Android正式签名、JPush及四家厂商通道真机矩阵；
4. iOS正式签名/真机构建、Apple/微信登录、APNs和TestFlight；
5. StoreKit商品、沙盒购买/恢复/退款与服务端通知；
6. 双账号双真机3秒同步P95；
7. 真机断网/弱网/切网/杀进程/权限拒绝矩阵；
8. staging k6性能与容量结果；
9. 真实Bucket私有策略、告警到人、RDS PITR/加密恢复；
10. 正式运营主体、客服、隐私/用户协议法律审核、提审截图和演示账号；
11. 30户连续14天封闭测试和产品成立指标。

---

## 12. 推荐接手顺序

### 阶段A：托管和CI

1. 已配置并推送产品仓库`liyimil/HECHONG`。
2. 已修复干净Runner缺少内部Domain/Database构建产物的问题。
3. 已取得Node、Android和macOS iOS三项Hosted Push绿灯，证据为CI #29883750457。
4. PR #1在提交`4f17984`上的`pull_request`运行#31060694287三项全绿；`main`严格Required Checks与管理员保护已启用。阶段A完成。

### 阶段B：staging

1. 创建独立RDS PostgreSQL、Tair/Redis、私有OSS、HTTPS域名和密钥。
2. 部署API与Worker不可变镜像，执行迁移和健康检查。
3. 配置日志、Prometheus/SLS和告警接收人。
4. 执行运行时冒烟、k6、逻辑恢复和云PITR演练。

### 阶段C：平台服务与真机

1. ~~接阿里云短信Provider~~ → 适配器骨架已完成（`aliyun-sms.provider.ts` + 6单测），需接入真实签名/模板/AccessKey冒烟。
2. 配置JPush与华为/小米/OPPO/vivo通道、Android正式签名。
3. 在macOS完成Apple Developer、APNs、Associated Domains、微信Universal Link和TestFlight。
4. 配置StoreKit商品和沙盒。
5. 执行双真机同步、通知、离线、权限和可访问性矩阵。

阶段C已完成的本地工作：
- 阿里云短信适配器骨架 + 环境变量 + 工厂升级 + 单测
- HTTP集成覆盖单次时间调整、重试、取消、跳过、撤销、纠正、CSV导出和成员移除。
- OpenAPI请求契约已补齐：41个DTO schema均有字段，生成器会拒绝空DTO；`performedByUserId`明确标注为`WRONG_ACTOR`时条件必填；复审66个操作后，Flutter消费56个，剩余10个中2个为健康/内部端点、8个为客户端候选缺口
- Flutter今日页已落地照护记录完成时间纠正：确定性幂等键、服务端并发回查、家庭IANA时区、主记录/最新执行分离、审计操作人、控制器与Drift版本单调合并及未来时间双端拒绝均有自动化覆盖
- 数据残留检查：确认清理逻辑完备，无遗漏
- OpenAPI spec重新生成校验：与源码一致，无差异
- Prisma查询审计：无N+1问题；新增2个复合索引（`care_records(taskId, validity, createdAt)` 和 `audit_logs(householdId, createdAt, id)`）覆盖today端点和时间线分页的热路径

### 阶段D：封测和发布门禁

1. 补齐运营主体、客服、法律文案、截图、演示账号和购买说明。
2. 招募30户，至少20户多人、5户长期用药、5户有托管经历，连续14天。
3. 用`deploy/product-validation-queries.sql`生成指标。
4. 四项产品成立标准满足至少三项后才继续公开测试。
5. 更新`IMPLEMENTATION_STATUS.md`和`RELEASE_ACCEPTANCE.md`，每个外部结果记录设备、版本、日期、操作者和证据链接。

---

## 13. 下一位AI的工作协议

- 每次开始以工作区、外部服务和测试输出为事实来源，不只相信本文。
- 对照`IMPLEMENTATION_PLAN.md`逐项推进，不把目标缩成“源码完成”。
- 只修改与当前任务有关的文件；保留用户和前任AI变更。
- 新行为补测试，先运行最窄测试，再运行相关全量检查。
- 任何外部验证都保存证据文件，更新状态表但不夸大结论。
- 不打印或提交`.env`、Token、P8、keystore密码、短信/JPush/云密钥。
- 任何数据库删除、Redis清理、Git历史重写和云资源变更先确认准确目标。
- 若缺少产品方账号/设备/域名，不伪造配置；完成所有仍可本地推进的工作，然后明确请求所需输入。
- 只有G0～G9全部验收、外部门禁有证据、30户测试完成，才可以宣布完整目标完成。

---

## 14. 文档索引

| 文档 | 用途 |
| --- | --- |
| [任务与配置清单](./TASK_CHECKLIST.md) | G0～G9逐项状态、已有/缺失配置和下一动作 |
| [实施计划](./IMPLEMENTATION_PLAN.md) | 原始目标、任务ID和验收条件 |
| [架构文档](./ARCHITECTURE.md) | 领域边界、数据流、同步和部署架构 |
| [技术选型](./TECHNOLOGY_SELECTION.md) | Flutter/Nest/PostgreSQL/Redis等选择依据 |
| [实施状态](./IMPLEMENTATION_STATUS.md) | 当前状态摘要 |
| [发布验收](./RELEASE_ACCEPTANCE.md) | 自动化证据与外部门禁 |
| [移动端构建手册](./MOBILE_BUILD_RUNBOOK.md) | Android/iOS构建、签名和真机步骤 |
| [OAuth手册](./OAUTH_RUNBOOK.md) | 微信与Apple登录联调 |
| [Apple IAP手册](./APPLE-IAP-RUNBOOK.md) | StoreKit与服务端验签 |
| [性能测试](./PERFORMANCE_TEST.md) | k6数据准备与执行 |
| [运维手册](./OPERATIONS.md) | 部署、告警、备份和事故处理 |
| [数据保留](./DATA_RETENTION.md) | 数据生命周期 |
| [第三方SDK与隐私](./THIRD_PARTY_SDK_AND_PRIVACY.md) | SDK合规和抓包清单 |
| [应用审核清单](./APP_REVIEW_CHECKLIST.md) | 双端提审材料 |
| [封测工具包](./CLOSED_BETA_TEST_KIT.md) | 30户14天测试执行 |

---

## 15. 交接停止点

本轮已把核心代码、Android模拟器、真实PostgreSQL并发、真实API纵向HTTP流程、运行时冒烟、备份恢复、自动测试、Git远端以及Hosted Node/Android/iOS三平台CI推进到可交接状态，并在本机补齐移动端照护记录完成时间纠正流程。

完整目标仍保持活动状态。既有托管PR CI和分支保护已闭环，但本轮变更尚无Hosted CI；本地仍可继续补齐单次任务覆盖/取消等客户端候选，外部门禁则依赖staging、平台账号、正式签名和真实设备。取得这些输入后应按第12节继续，而不是重写现有架构或重复已有自动化功能。
