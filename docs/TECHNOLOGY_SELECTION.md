# 和宠——MVP 技术选型文档

| 项目 | 内容 |
| --- | --- |
| 文档版本 | V1.0 |
| 文档状态 | 推荐技术基线 |
| 对应产品阶段 | MVP（6～8周） |
| 目标平台 | iOS、Android |
| 目标市场 | 中国大陆优先 |
| 文档日期 | 2026年7月18日 |
| 关联文档 | [产品与技术架构文档](./ARCHITECTURE.md) |
| 实施计划 | [MVP目标与任务拆解](./IMPLEMENTATION_PLAN.md) |

---

## 1. 文档目的

本文档确定和宠MVP的推荐技术基线，并说明每项技术的选择理由、使用边界、替代方案和变更条件。

选型服务于以下产品目标：

- 6～8周内交付iOS和Android可测试版本。
- 普通任务操作即时反馈，多成员状态快速同步。
- 服务端可靠阻止重复用药等高风险操作。
- 支持通知、离线记录、数据导出和账号注销。
- 优先服务中国大陆用户，同时保留后续海外扩展能力。

本文档不是依赖版本清单。项目初始化时应锁定完整依赖版本并提交锁文件；任何大版本升级都需要单独评估和回归。

---

## 2. 选型前提

当前仓库没有既有代码和团队技术栈信息，因此本文档采用以下假设：

1. MVP研发团队规模约为3～6人。
2. 团队需要同时维护iOS和Android，不具备两套完整原生团队。
3. 产品初期并发量较低，但任务完成、用药记录和权限必须从第一天保证正确。
4. 首发数据和主要云资源部署在中国大陆。
5. 团队能够使用TypeScript进行服务端开发，并接受Dart作为移动端语言。
6. MVP不建设Kubernetes、Kafka、微服务或数据湖。

如果团队已有成熟的React Native、Java或Go生产体系，应优先复用既有能力，再通过本文档中的验收标准判断是否需要更换，而不是为了统一文档而重写成熟基础设施。

---

## 3. 选型原则

1. **正确性优先**：高风险任务依赖数据库事务、唯一约束和条件更新，不依赖缓存或消息队列保证正确。
2. **成熟优先**：选择有稳定维护、文档和移动端生产案例的技术。
3. **少即是多**：一个组件只承担明确职责，不为可能出现的远期规模预建复杂平台。
4. **可替换但不空泛抽象**：只对推送、短信、登录、支付、对象存储等外部提供方建立适配层。
5. **托管优先**：数据库、缓存和对象存储使用托管服务，团队精力集中在业务闭环。
6. **锁版本、慢升级**：运行时使用LTS版本；依赖通过锁文件固定；大版本不自动升级。
7. **本地可运行**：开发环境可通过少量命令启动，不依赖开发者手工创建大量云资源。

---

## 4. 最终推荐技术栈

| 层级 | 推荐选择 | MVP用途 |
| --- | --- | --- |
| 移动端 | Flutter稳定版 + Dart | iOS、Android共享主要业务代码 |
| 最低系统 | Android API 24、iOS 13 | 与Flutter当前支持基线一致 |
| 客户端架构 | Feature-first + MVVM/Repository | 页面状态、领域操作与数据源分离 |
| 状态管理 | Riverpod稳定版 | 依赖注入、异步状态和可测试性 |
| 路由 | go_router | 声明式路由、邀请链接和通知深链 |
| 网络 | Dio | HTTPS、超时、拦截器和请求取消 |
| 本地数据库 | SQLite + Drift | 7天缓存、今日任务和待同步队列 |
| 安全存储 | flutter_secure_storage或平台等效能力 | 刷新令牌、设备密钥 |
| 服务端运行时 | Node.js 24 LTS + TypeScript strict | API与后台任务 |
| 服务端框架 | NestJS稳定版 | 模块化单体、鉴权、OpenAPI和WebSocket |
| HTTP适配器 | NestJS默认Express适配器 | 降低MVP集成和排障成本 |
| API | REST/JSON + OpenAPI | 主业务读写和客户端契约 |
| 实时通道 | Socket.IO 4.x | 前台变更提示，不承载最终事实 |
| 主数据库 | PostgreSQL 17 | 事务、约束、审计和增量游标 |
| 数据访问 | Prisma ORM稳定版 | Schema、迁移、类型安全查询和事务 |
| 缓存/队列 | Redis协议兼容服务 + BullMQ 5.x | 限流、延迟通知、异步任务 |
| 对象存储 | 阿里云OSS | 头像、导出文件和后续医疗附件 |
| 推送 | 极光JPush + 厂商通道 | iOS APNs及中国Android离线推送 |
| 云平台 | 阿里云中国大陆地域 | ECS、RDS PostgreSQL、Tair、OSS、SLS |
| 容器 | Docker | API和Worker一致构建与部署 |
| 反向代理 | 云负载均衡；本地使用Nginx可选 | HTTPS终止、健康检查和流量转发 |
| CI/CD | GitHub Actions + Fastlane | 检查、构建、签名和发布 |
| 服务端测试 | Jest + Testcontainers | 单元、数据库集成和并发测试 |
| 客户端测试 | flutter_test + integration_test | ViewModel、组件和核心流程测试 |
| 可观测性 | OpenTelemetry接口 + 阿里云SLS/云监控 | 日志、指标、追踪和告警 |
| 产品埋点 | 自有事件接口，服务端异步落库 | MVP指标验证，不接收自由文本 |

项目初始化时以“当日最新兼容稳定版本”为准生成锁文件，但运行时固定使用Node.js 24 LTS，不使用仍处于Current阶段的Node.js 26。

---

## 5. 移动端选型

### 5.1 选择 Flutter

选择Flutter的主要原因：

- 同一套UI和业务代码覆盖iOS与Android，适合6～8周MVP周期。
- 可以通过插件或平台通道接入APNs、Android厂商推送、支付、微信登录和系统权限。
- 今日任务卡片、时间线、状态动画和深色模式等界面容易保持跨端一致。
- Dart空安全和编译期检查有利于减少移动端状态错误。
- Flutter官方当前同时支持Android API 24～36和iOS 13～26，可将MVP最低版本直接设为Android 7和iOS 13。

Flutter并不能消除原生开发工作。以下能力仍需要至少一名成员具备Xcode、Swift、Gradle和Kotlin排障能力：

- iOS推送证书、Universal Links、Sign in with Apple和StoreKit。
- Android厂商推送配置、签名、渠道包和应用市场审核。
- 原生权限文案、后台行为和通知快捷操作。

### 5.2 未选择 React Native 的原因

React Native同样可行，尤其适合已有TypeScript移动团队的情况。当前默认选择Flutter，是因为：

- 项目没有既有React或React Native资产可复用。
- 中国Android厂商推送、渠道配置和支付最终都可能需要原生模块；使用Expo托管模式并不能完全消除原生工程维护。
- 本产品UI以任务状态和表单为主，Flutter的跨端一致性收益较高。

触发改选React Native的条件：团队至少两名核心客户端成员已有React Native生产经验，而无人具备Flutter经验。此时团队熟练度应高于框架偏好。

### 5.3 客户端架构

采用按业务功能组织的MVVM/Repository结构：

```text
lib/
  app/
    app.dart
    router.dart
    theme/
  core/
    api/
    database/
    auth/
    sync/
    push/
    errors/
  features/
    onboarding/
    household/
    today/
    timeline/
    pets/
    plans/
    settings/
  shared/
    widgets/
    models/
```

每个功能目录按需包含：

```text
today/
  data/
    today_repository.dart
    today_api_service.dart
    today_local_dao.dart
  domain/
    complete_task.dart
  presentation/
    today_page.dart
    today_view_model.dart
    today_state.dart
```

简单功能不强制建立空的`domain`层。只有当一个操作组合多个Repository、涉及离线队列或存在复杂业务分支时，才增加Use Case。

### 5.4 状态管理：Riverpod

使用范围：

- 当前登录用户、家庭和宠物选择。
- 页面ViewModel及异步加载状态。
- Repository与Service依赖注入。
- 网络、同步和通知权限状态。

限制：

- 不把整个数据库复制进全局状态。
- 本地缓存以Drift为事实来源，通过Stream驱动页面刷新。
- 不在Widget中直接编写API调用和同步冲突处理。
- Provider按功能拆分，避免单个全局“AppState”不断膨胀。

### 5.5 本地数据库：SQLite + Drift

选择原因：

- 今日任务、记录和待同步操作天然是关系数据。
- Drift提供类型安全查询、事务和Schema迁移。
- 可通过响应式查询直接刷新今日页。
- SQLite便于离线测试、导出调试和处理多表更新。

客户端表至少包括：

- `local_household`
- `local_pet`
- `local_task`
- `local_record`
- `local_mutation`
- `sync_cursor`
- `local_notification_preference`

本地库不保存完整历史和长期附件，只缓存最近7天及当前必要数据。退出账号或成员权限被收回后，删除对应家庭的本地业务缓存和待同步凭据。

### 5.6 网络与序列化

- 使用Dio统一设置超时、认证头、请求追踪ID和刷新令牌流程。
- API数据模型通过OpenAPI生成或`json_serializable`生成序列化代码，禁止手写大量动态Map转换。
- 写请求失败时先判断稳定业务错误码，再判断是否重试。
- 幂等请求的`request_id`在操作进入本地队列时生成并持久化，重试不得重新生成。
- 指数退避只用于网络错误、超时和明确可重试的5xx；业务冲突不自动重试。

### 5.7 路由与深链

使用`go_router`处理：

- 家庭邀请链接。
- 通知点击进入具体任务。
- 登录后恢复原目标页面。
- 权限失效时返回今日页或家庭选择页。

所有深链参数只用于定位资源；进入页面后仍需向服务端确认用户权限和任务最新状态。

---

## 6. 服务端选型

### 6.1 Node.js 24 LTS

截至本文档日期，Node.js 24为LTS版本，Node.js 26仍处于Current阶段。生产环境选择Node.js 24 LTS，原因是：

- 获得长期安全修复和生态兼容性。
- TypeScript生态适合快速实现API、后台任务和第三方服务适配。
- 产品性能瓶颈主要在数据库、外部推送和网络，而不是CPU密集计算。

运行时要求：

- 使用精确的容器基础镜像版本和镜像摘要。
- 每月评估同一LTS主版本的安全补丁升级。
- 不在生产环境自动升级Node主版本。

### 6.2 NestJS 模块化单体

选择NestJS是因为它提供清晰的Module、Controller、Provider、Guard和Interceptor边界，并能统一REST、OpenAPI、WebSocket和后台依赖组织。

建议目录：

```text
apps/
  api/
  worker/
packages/
  config/
  database/
  domain/
  observability/
  testing/
```

业务模块：

```text
auth
users
households
memberships
invitations
pets
care-plans
care-tasks
care-records
sync
notifications
subscriptions
exports
audit
```

API和Worker共享领域与数据访问代码，但使用不同启动入口。模块间只通过公开Application Service调用，不直接跨模块修改数据库实体。

### 6.3 使用 Express 适配器

NestJS默认Express适配器拥有更低的集成风险和更广泛中间件兼容性。MVP请求量不需要为Fastify的理论吞吐收益增加适配成本。

只有在完成真实压测、确认HTTP框架成为瓶颈且现有中间件兼容时，才评估Fastify。数据库查询、索引和通知队列应先优化。

### 6.4 REST + OpenAPI

主业务API采用REST/JSON：

- 客户端调试和抓包简单。
- 任务完成、成员管理和计划配置具有明确资源边界。
- NestJS可生成OpenAPI文档，用于客户端模型和测试契约。
- 不引入GraphQL缓存、权限和N+1查询复杂度。

OpenAPI文档进入版本控制并在CI中检查破坏性变更。生产环境不公开Swagger UI，仅保留受保护或构建产出的规范文件。

### 6.5 实时通道：Socket.IO

Socket.IO只发送以下轻量事件：

```json
{
  "type": "household.changed",
  "householdId": "...",
  "latestCursor": 1251
}
```

选择它是为了利用成熟的连接恢复、心跳和降级能力，但不能把它当作可靠消息总线。Socket.IO官方文档说明默认消息到达语义为“至多一次”，断线期间服务端事件不会自动补发。

因此：

- 所有可见变更先持久化到PostgreSQL的`change_event`。
- 客户端保存最后游标并通过增量API补齐。
- Socket.IO仅提示“现在可以刷新”。
- 多实例部署时使用Redis适配器广播，但业务可靠性仍来自数据库游标。

---

## 7. 数据库与数据访问

### 7.1 PostgreSQL 17

选择PostgreSQL的原因：

- 强事务和丰富约束适合任务完成、记录、审计和Outbox的原子写入。
- 支持条件索引、`timestamptz`、JSONB和高质量查询计划。
- 适合基于家庭序号的增量同步和游标分页。
- 托管云服务成熟，备份和时间点恢复路径明确。

选择17而不直接追逐最新大版本，是为了优先获得云服务、驱动和工具链的成熟兼容。项目创建前应确认所选RDS地域已提供受支持版本；若只提供16，MVP可以使用16，不影响架构。

### 7.2 Prisma ORM

Prisma负责：

- Schema定义和迁移。
- 常规类型安全查询。
- 事务封装。
- 开发和测试数据库生成。

Prisma官方支持交互式事务、幂等设计和基于版本字段的乐观并发控制，适合和宠的任务完成场景。

使用边界：

- 高风险任务的条件更新必须落实为单条条件更新或短事务。
- 数据库唯一约束必须写入迁移，不能只写在应用校验中。
- Prisma难以清晰表达的部分索引、约束或锁语义，使用审查过的参数化SQL迁移和查询。
- 不在事务中调用推送、短信、对象存储或支付接口。
- 事务尽可能短，不把用户输入处理和复杂网络逻辑放入事务。

### 7.3 关键数据库规则

必须通过数据库迁移建立：

- `idempotency_request(user_id, request_id)`唯一。
- `care_task(plan_id, scheduled_start_at, occurrence_index)`唯一。
- `notification(dedupe_key)`唯一。
- `membership(user_id, household_id)`有效关系唯一。
- 高风险任务直接完成主记录的唯一性约束。
- `change_event(household_id, seq)`唯一。

时间字段统一使用`timestamptz`；任务计划另存IANA时区名称。金额使用最小货币单位整数；剂量使用定点数和明确单位，不使用浮点数。

### 7.4 数据库迁移

- Prisma Migration生成迁移框架。
- 需要部分索引、并发约束或特殊SQL时人工补充。
- 每个迁移在空数据库和上一版本数据副本上测试。
- 生产迁移采用向后兼容的expand/contract方式。
- 禁止应用启动时自动执行未经审核的生产迁移。

---

## 8. 缓存、队列与后台任务

### 8.1 Redis 协议兼容服务

生产环境选择阿里云Tair的Redis开源版兼容能力，开发环境使用官方Redis容器。

用途：

- BullMQ延迟任务和重试。
- API限流和邀请码尝试计数。
- Socket.IO多实例广播。
- 短期热点缓存。

禁止用途：

- 不把任务最终状态只放Redis。
- 不用Redis分布式锁代替数据库高风险条件更新。
- 不把Redis Pub/Sub当作可恢复的家庭变更历史。
- 不让Redis数据丢失导致照护记录丢失。

### 8.2 BullMQ 5

BullMQ用于：

- 提前提醒、到期提醒和逾期升级。
- 事务Outbox分发。
- 数据导出。
- 过期邀请和后续临时照护清理。
- 非实时的统计聚合。

BullMQ提供延迟任务、重试和任务去重，但队列去重不是业务幂等的替代品。业务去重键同时写入PostgreSQL，Worker执行前重新读取任务和通知状态。

任务约定：

- `jobId`使用稳定业务去重键的安全编码。
- Worker处理器必须幂等。
- 重试采用有限次数和指数退避。
- 最终失败进入失败队列并触发告警。
- 已完成任务可删除队列Job，但PostgreSQL保留发送结果。
- 服务启动时可从数据库扫描未来通知，重建缺失的延迟任务。

### 8.3 不选择 Kafka/RabbitMQ

MVP没有需要高吞吐事件流或多个独立消费者团队的场景。PostgreSQL Outbox加BullMQ足以满足通知、导出和同步提示。

触发重新评估的条件：

- 单一Redis队列持续无法满足容量或隔离要求。
- 出现多个独立服务需要长期重放领域事件。
- 事件吞吐和保留需求明显超出关系数据库Outbox能力。

---

## 9. 推送与通知技术

### 9.1 选择极光 JPush

中国大陆Android后台推送需要覆盖不同厂商通道。MVP选择极光JPush作为统一推送入口，并接入其Android厂商通道；iOS通过其APNs能力发送。

选择原因：

- 官方提供Android、iOS和Flutter接入能力。
- 可统一调用服务端HTTPS API。
- 提供厂商通道适配和排查工具。
- 避免MVP分别维护华为、小米、OPPO、vivo等服务端协议。

当前官方资源页显示Android和iOS SDK均有持续更新，但实际集成版本必须在项目初始化时再次核对Flutter插件、原生SDK和各厂商插件的兼容矩阵。

### 9.2 推送适配层

服务端定义内部接口：

```text
PushProvider.send(message)
PushProvider.queryReceipt(providerMessageId)
PushProvider.invalidateDeviceToken(token)
```

业务模块只生成内部`PushMessage`，不直接组装JPush请求。数据库保存提供方、业务去重键、提供方消息ID和发送结果。

这层抽象是必要的，因为：

- 海外版本可能改为APNs + FCM。
- 厂商配额和消息分类规则可能调整。
- 推送提供方故障时可能需要切换。

### 9.3 SDK合规

- 第三方推送SDK不得在用户同意隐私政策前初始化或收集非必要标识。
- 将JPush及厂商SDK的数据类型、目的、提供方和隐私链接写入第三方SDK清单。
- 推送令牌和Registration ID视为设备标识，日志中脱敏。
- 用户关闭通知后停止非必要推送受众计算，同时保留App内提醒状态。
- Android 13及以上在用户创建第一条提醒后申请`POST_NOTIFICATIONS`。

### 9.4 不直接依赖定时本地通知

家庭协作状态会被其他成员改变，因此服务端提醒是主路径。本地定时通知无法可靠获知任务已被家人完成，只可在未来作为网络异常时的辅助能力，MVP不使用它作为核心提醒来源。

---

## 10. 登录、短信与邀请

### 10.1 登录方案

推荐分两阶段：

#### MVP内测

- 手机号短信验证码作为统一主账号。
- Apple和微信身份表结构预留，但不阻塞最早的30户测试。

#### 公开测试

- iOS支持Sign in with Apple。
- iOS和Android支持微信登录。
- 用户可在登录后绑定或解绑登录方式，避免产生多个账号。

如果iOS使用微信等第三方登录，需满足App Store当前的登录服务规则，提供符合其条件的等效登录选项。账号合并必须要求重新验证两种身份，禁止仅凭相同昵称或手机号猜测为同一用户。

### 10.2 短信服务

默认使用与云平台一致的阿里云短信，服务端通过`SmsProvider`适配层调用。短信验证码：

- 5分钟有效。
- 单验证码只成功使用一次。
- 按手机号、IP、设备和账号多维限流。
- 返回统一文案防止账号枚举。
- 验证码摘要存储，不明文写日志。

### 10.3 邀请链接

- 使用HTTPS Universal Link/App Link。
- 链接令牌至少128位随机熵，数据库只存摘要。
- 六位家庭码仅用于手工输入，必须短时有效并限流。
- 二维码只编码邀请链接。

---

## 11. 支付与会员权益

### 11.1 服务端权益模型

无论支付渠道如何，服务端统一维护：

- `product`
- `purchase`
- `subscription`
- `entitlement`
- `payment_event`

客户端不能自行决定家庭版权益。所有购买回执由服务端验证，重复通知和恢复购买必须幂等。

### 11.2 iOS

家庭版属于App内数字功能解锁。根据当前App Store审核规则，iOS端使用StoreKit应用内购买：

- 年度版使用自动续期订阅或明确的非续期方案，最终由商业策略决定。
- 终身版使用非消耗型项目。
- 支持恢复购买。
- 服务端处理App Store Server Notifications并验证交易。
- 购买归属家庭创建者，但权益作用于家庭。

不得在中国大陆App Store版本中使用兑换码、外部付款按钮或微信支付直接绕过应用内购买解锁数字功能。

### 11.3 Android

中国大陆Android发行渠道和支付政策不统一，因此不在基础领域模型中绑定单一支付SDK。

推荐路径：

1. 30户封闭测试通过后台白名单或创始家庭兑换资格验证功能，不接真实支付。
2. 确认首批上架渠道后，为对应渠道实现`PaymentProvider`。
3. 若渠道允许，接入微信支付/支付宝；若要求渠道支付，使用渠道SDK。
4. 所有渠道最终转换成统一服务端权益事件。

支付渠道必须在提审前形成单独ADR，不能在未确认商店政策时提前固化。

### 11.4 会员到期

- 不删除或隐藏已有历史。
- 只限制新增高级计划、临时照护、附件容量和高级导出。
- 到期判断由服务端完成。
- 客户端离线时只可沿用短期权益缓存，不允许无限期离线创建高级内容。

---

## 12. 云基础设施

### 12.1 选择阿里云

MVP首发选择阿里云中国大陆地域，组合如下：

| 能力 | 服务 |
| --- | --- |
| API与Worker计算 | ECS + Docker |
| 主数据库 | RDS PostgreSQL |
| Redis协议服务 | Tair Redis开源版 |
| 文件 | OSS私有Bucket |
| 负载均衡 | ALB或SLB |
| 容器镜像 | ACR |
| 日志 | SLS |
| 指标与告警 | 云监控 |
| 密钥 | KMS或等效密钥管理 |
| DNS与证书 | 云解析DNS + 证书服务 |

选择原因：

- 中国大陆网络和数据驻留路径清晰。
- 数据库、Redis兼容服务和对象存储均有托管能力。
- 不需要MVP团队自建数据库高可用和备份系统。
- OSS支持私有访问、临时凭证和移动端直传路径。

如果团队已有腾讯云生产经验和企业账户，可整体替换为腾讯云同类服务；不建议在同一MVP中混用多家云来追求理论容灾。

### 12.2 不使用 Kubernetes

MVP只需要API和Worker两个应用进程。使用Docker构建，在ECS上通过受控部署脚本或轻量容器服务运行即可。

重新评估Kubernetes的条件：

- 部署单元明显增加并由多个团队独立发布。
- 自动扩缩容和流量治理需求超过云负载均衡与ECS能力。
- 团队已有可靠的Kubernetes运维能力。

### 12.3 环境配置

```text
local       本地Docker Compose：PostgreSQL、Redis、Mock服务
staging     独立云资源、测试推送和沙盒支付
production  独立账号或资源组、生产推送和正式支付
```

环境之间不共享数据库、Bucket、Redis、推送AppKey、OAuth密钥和支付密钥。生产数据不得复制到本地或预发布环境。

### 12.4 部署阶段

封闭测试阶段：

- 1个API实例。
- 1个Worker进程。
- 托管RDS PostgreSQL。
- 小规格Tair Redis兼容实例。
- 私有OSS Bucket。

公开测试前：

- API至少两个实例并放在负载均衡后。
- Worker具备重启和任务重领能力。
- 数据库启用自动备份和时间点恢复。
- Redis开启持久化或托管高可用，但仍可从数据库重建关键任务。
- 完成一次实际恢复演练。

---

## 13. 可观测性与产品分析

### 13.1 服务端

- 统一JSON结构化日志。
- 使用请求追踪ID贯穿API、数据库事务、Outbox、Worker和推送请求。
- 通过OpenTelemetry标准接口采集Trace和Metric，初期输出到SLS/云监控。
- 日志字段采用白名单，默认禁止打印请求体。
- 药物备注、附件内容、自由文本、完整手机号和令牌不得进入日志。

### 13.2 移动端崩溃

封闭测试阶段使用：

- Flutter框架错误上报到自有受限接口。
- iOS TestFlight和Android测试渠道的原生崩溃报告。

公开测试前再选择并接入国内可用的崩溃分析SDK。接入前必须完成SDK数据清单、隐私政策和用户同意时机审查；不为了一个统计面板提前引入多套第三方采集SDK。

### 13.3 产品埋点

MVP使用自有`/v1/events`接口接收固定Schema事件：

```json
{
  "event": "care_task_completed",
  "occurredAt": "2026-07-18T08:03:00+08:00",
  "householdId": "opaque-id",
  "properties": {
    "taskType": "MEDICATION",
    "source": "APP",
    "wasOffline": false
  }
}
```

事件属性只允许预定义枚举和数值，不接受备注、药名、附件或任意自由文本。早期数据量可以落PostgreSQL独立Schema；当分析查询影响业务库或事件量显著增长后，再迁移ClickHouse等分析存储。

---

## 14. 测试技术选型

### 14.1 服务端

| 测试类型 | 工具 | 重点 |
| --- | --- | --- |
| 单元测试 | Jest | 计划规则、权限和风险分级 |
| 数据库集成 | Jest + Testcontainers PostgreSQL | 事务、约束和迁移 |
| API集成 | Nest测试模块 + HTTP测试客户端 | 鉴权、稳定错误码和幂等 |
| Worker测试 | Jest + Redis测试容器 | 延迟、重试、去重和重建 |
| 契约测试 | OpenAPI校验 | 客户端兼容性 |
| 并发测试 | 自定义并发测试脚本 | 同时完成高风险任务 |

核心并发测试必须连接真实PostgreSQL，不能用内存数据库代替。

### 14.2 客户端

| 测试类型 | 工具 | 重点 |
| --- | --- | --- |
| Dart单元测试 | `flutter_test` | ViewModel、Repository和冲突处理 |
| Widget测试 | `flutter_test` | 状态卡片、撤销和可访问性 |
| 数据库测试 | Drift内存数据库 | 迁移、缓存和待同步队列 |
| 集成测试 | `integration_test` | 创建宠物、完成任务、邀请加入 |
| 真机测试 | iOS/主流Android设备 | 推送、后台、权限和深链 |

### 14.3 必须自动化的关键场景

1. 相同`request_id`提交100次，只产生一条有效记录。
2. 50个并发请求完成同一高风险任务，只有一个直接成功。
3. 任务完成事务提交后，通知Worker不再发送未触发提醒。
4. Worker在发送前崩溃并重启，不生成重复业务通知。
5. 客户端离线完成后重启App，待同步请求仍使用原ID。
6. 离线高风险请求与服务端已完成记录冲突时，不自动生成第二条有效记录。
7. 成员被移除后，旧令牌和离线队列均无法写入家庭。
8. 会员到期后可以读取历史，但不能新增超出权益的高级内容。

---

## 15. CI/CD 与工程质量

### 15.1 代码仓库建议

采用Monorepo，但不引入复杂构建平台：

```text
apps/
  mobile/
  api/
  worker/
packages/
  domain/
  database/
docs/
infra/
```

移动端Dart代码与服务端TypeScript代码不强行共享模型源码，通过OpenAPI共享契约。

### 15.2 Pull Request 检查

移动端：

```text
dart format --set-exit-if-changed
flutter analyze
flutter test
flutter build apk --debug
```

服务端：

```text
lint
typecheck
unit tests
database integration tests
OpenAPI compatibility check
production build
container build
```

数据库：

- 在空数据库执行全部迁移。
- 从上一发布版本升级并运行回归。
- 检查是否出现无条件大表重写或不可逆删除。

### 15.3 发布

- 服务端构建不可变Docker镜像并记录Git提交。
- 先部署staging并执行冒烟测试。
- 生产数据库迁移与代码发布分步骤进行。
- 客户端使用Fastlane管理签名、构建和上传，但证书及密钥放入受控密钥存储。
- iOS通过TestFlight，Android通过选定测试渠道分发。
- 高风险、推送和支付功能均受服务端功能开关控制。

---

## 16. 明确不选的技术

| 技术/方案 | MVP不选择的原因 | 重新评估条件 |
| --- | --- | --- |
| 原生Swift + Kotlin双端 | 团队和周期成本高 | 出现大量平台专属体验或团队扩充 |
| 微服务 | 增加事务、部署和排障复杂度 | 模块有独立团队和扩缩容需求 |
| Kubernetes | 两个部署单元无需集群编排 | 服务数量和运维团队成熟 |
| Kafka | 当前事件量和消费者数量不足 | 需要长期事件重放与多消费者 |
| GraphQL | 增加权限、缓存和客户端复杂度 | REST聚合接口无法满足复杂多端查询 |
| MongoDB作为主库 | 核心业务依赖关系约束和事务 | 出现独立、弱关系的文档型场景 |
| Firebase作为核心后端 | 中国大陆可达性和厂商推送不匹配 | 海外独立版本 |
| 纯本地通知 | 无法及时获知家人已完成任务 | 仅作为网络异常辅助提醒 |
| CRDT自动合并 | 高风险用药冲突不应自动合并 | 未来低风险自由记录协作场景 |
| Elasticsearch | 30天时间线可由PostgreSQL索引满足 | 出现大规模全文搜索需求 |
| 第三方通用埋点SDK | 早期隐私成本高于收益 | 自有事件管道无法满足分析需求 |

---

## 17. 风险与验证计划

| 风险 | 影响 | 上线前验证 |
| --- | --- | --- |
| 团队不熟悉Flutter | 开发速度低于预期 | 3天完成登录、今日卡片和原生推送Spike |
| JPush厂商通道配置复杂 | Android离线提醒丢失 | 覆盖华为、小米、OPPO、vivo真机矩阵 |
| Socket.IO被误当可靠消息 | 断线后状态缺失 | 强制断网并用游标补齐测试 |
| Prisma无法表达部分约束 | 并发规则落空 | 迁移中加入原生约束并进行50并发测试 |
| Redis延迟任务丢失 | 提醒遗漏 | 从Notification表重建未来任务演练 |
| 第三方SDK提前采集 | 合规和提审风险 | 隐私同意前抓包测试 |
| Android支付渠道不确定 | 正式商业化延期 | 产品验证阶段不依赖真实支付，提审前ADR |
| 单ECS封闭测试故障 | 暂时不可用 | 公测前扩为至少两个API实例 |

### 17.1 第一周技术验证

正式开发前完成四个短验证：

1. Flutter同时构建iOS和Android，接收JPush测试通知并完成深链跳转。
2. NestJS + Prisma + PostgreSQL实现高风险任务条件完成，执行并发测试。
3. Drift保存本地任务和`request_id`，杀进程后恢复上传。
4. BullMQ创建延迟通知，模拟任务完成后取消，并验证发送前数据库重检。

任何验证失败都应先调整具体组件，不扩大整体架构范围。

---

## 18. 版本管理策略

- Flutter使用项目启动时的稳定版并提交版本管理配置。
- Node.js固定24 LTS主版本及精确补丁镜像。
- PostgreSQL固定17主版本，补丁升级由托管服务维护窗口执行。
- Dart使用`pubspec.lock`，Node使用单一包管理器锁文件。
- 禁止使用无上限版本范围和自动合并大版本升级。
- 每月集中处理安全更新；普通功能开发期间不顺手升级基础框架。
- 推送、支付、登录等原生SDK升级必须重新执行真机和隐私抓包测试。

---

## 19. 架构决策记录（ADR）

以下决策变更必须新增ADR，而不是直接改代码：

- Flutter改为React Native或原生双端。
- PostgreSQL改为其他主数据库。
- 模块化单体拆分微服务。
- JPush更换或新增推送提供方。
- Android正式支付渠道。
- 云平台或数据地域变更。
- 高风险离线任务由允许改为禁止，或相反。
- 引入第三方分析、广告或AI SDK。

ADR至少记录：背景、选择、备选、后果、迁移方式和回滚方案。

---

## 20. 官方参考资料

以下资料用于核对本文档日期时的技术能力和平台规则，依赖接入前仍应再次确认：

- [Flutter支持的平台版本](https://docs.flutter.dev/reference/supported-platforms)
- [Flutter应用架构指南](https://docs.flutter.dev/app-architecture/guide)
- [Node.js版本与LTS状态](https://nodejs.org/en/about/previous-releases)
- [NestJS官方文档](https://docs.nestjs.com/)
- [NestJS OpenAPI](https://docs.nestjs.com/openapi/introduction)
- [PostgreSQL官方文档](https://www.postgresql.org/docs/)
- [Prisma事务与乐观并发控制](https://www.prisma.io/docs/orm/prisma-client/queries/transactions)
- [BullMQ任务调度](https://docs.bullmq.io/guide/job-schedulers)
- [BullMQ任务去重](https://docs.bullmq.io/guide/jobs/deduplication)
- [Socket.IO消息送达语义](https://socket.io/docs/v4/delivery-guarantees/)
- [Android通知运行时权限](https://developer.android.com/develop/ui/compose/notifications/notification-permission)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [极光推送官方文档](https://docs.jiguang.cn/jpush)
- [极光推送SDK资源页](https://docs.jiguang.cn/jpush/resources)
- [极光Android厂商通道指南](https://docs.jiguang.cn/jpush/client/Android/android_3rd_guide)
- [阿里云RDS PostgreSQL](https://help.aliyun.com/zh/rds/apsaradb-rds-for-postgresql/)
- [阿里云Tair Redis兼容服务](https://help.aliyun.com/zh/redis/)
- [阿里云OSS](https://help.aliyun.com/zh/oss/)
- [Drift SQLite持久化库](https://pub.dev/packages/drift)

---

## 21. 最终选型结论

和宠MVP采用以下实现路线：

```text
Flutter移动端
  + Drift离线缓存与待同步队列
  + REST/OpenAPI主业务接口
  + Socket.IO前台变更提示
        ↓
Node.js 24 LTS + NestJS模块化单体
  + PostgreSQL 17作为最终事实来源
  + Prisma事务、迁移与类型安全查询
  + PostgreSQL Outbox
  + Redis/BullMQ异步通知
        ↓
JPush/APNs与Android厂商通道
  + 阿里云ECS、RDS、Tair、OSS和SLS
```

这一方案有意把复杂度集中在真正影响产品可信度的地方：数据库事务、幂等、离线冲突、权限和通知重检；同时避免在MVP阶段引入微服务、Kubernetes、Kafka和多套移动端代码。
