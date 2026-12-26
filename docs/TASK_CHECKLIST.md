# 和宠 MVP——任务与配置完整清单

更新时间：2026-12-24

依据：[IMPLEMENTATION_PLAN](./IMPLEMENTATION_PLAN.md)、[ARCHITECTURE](./ARCHITECTURE.md)、[TECHNOLOGY_SELECTION](./TECHNOLOGY_SELECTION.md)

交接说明：[HANDOFF](./HANDOFF.md)

## 1. 状态定义

| 标记 | 含义 |
| --- | --- |
| ✅ 已完成 | 代码存在且对应本机自动化/数据库证据通过；若验收要求本来就不依赖外部环境，可视为完成 |
| 🟡 部分完成 | 源码和部分自动化存在，但验收还要求Hosted CI、云、真机、平台账号或人工结果 |
| ⏳ 源码就绪 | 实现存在，尚无要求范围内的真实外部证据 |
| ❌ 未完成 | 必需实现、配置或真实验收尚未完成 |

注意：本清单中的“✅”不等于整个MVP可以发布。任何P0外部门禁未验收时，完整目标仍未完成。

---

## 2. G0 工程与技术基线

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G0-01 | Monorepo目录 | ✅ | `apps/mobile`、`apps/api`、`apps/worker`、`packages`；Node构建和Flutter检查曾通过 |
| G0-02 | Flutter双端工程 | 🟡 | Android 16/API 36模拟器已安装并启动主工作树Debug APK，Hosted ATD/APK和macOS Hosted iOS无签名构建通过；按原验收条件仍需Android真机启动 |
| G0-03 | NestJS API与Worker | ✅ | 两进程连接真实PostgreSQL和隔离Redis启动，健康与优雅关闭路径存在 |
| G0-04 | Docker Compose本地依赖 | ✅ | Docker Desktop 4.83 + Docker Compose v5.3.1；`docker compose -p hepet up -d` 启动 PostgreSQL 17-alpine 和 Redis 8-alpine 容器，健康检查通过，down/up 可重复 |
| G0-05 | Prisma迁移 | ✅ | PostgreSQL 17空库8个迁移成功；从7个迁移升级和空库迁移后与当前Prisma Schema差异均为零 |
| G0-06 | OpenAPI基线 | ✅ | `/v1`、统一错误体、`docs/openapi.json`、生成与CI差异检查；41个DTO schema非空并包含可推断校验约束，生成器拒绝空DTO |
| G0-07 | CI | ✅ | 已提交基线中，PR [#1](https://github.com/liyimil/HECHONG/pull/1)在提交`4f17984`上的`pull_request`运行[#31060694287](https://github.com/liyimil/HECHONG/actions/runs/31060694287)中Node/PG/Redis、Android集成/APK和macOS iOS无签名构建全绿；`main`严格要求`node`、`flutter-android`、`flutter-ios`且管理员同样受保护。本轮纠正变更尚无Hosted CI结果 |
| G0-08 | 配置与密钥 | ✅ | `.env.example`、Zod校验、Git忽略和密钥快速失败；生产密钥另见配置清单 |
| G0-09 | 请求追踪/日志脱敏 | ✅ | 请求ID、日志白名单、敏感字段测试 |
| G0-10 | 功能开关 | ✅ | `EXTRA_EXECUTION`环境/家庭/用户作用域、内部接口和审计 |
| SP-01 | JPush接收与深链 | ❌ | 源码和动作路由存在；必须Android真机收到真实推送并跳转 |
| SP-02 | PostgreSQL高风险并发 | ✅ | 50个不同请求：1成功、49个409、1条有效记录 |
| SP-03 | Drift离线恢复 | ✅ | 文件数据库重开保留requestId/payload/PENDING |
| SP-04 | BullMQ延迟与取消 | ✅ | 任务完成取消+发送前DB重检；Worker重启测试 |

G0下一步：补Android真机启动和JPush真机Spike；PR CI与分支保护门禁已闭环。

---

## 3. G1 账号、家庭与宠物

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G1-01 | 手机号验证码登录 | 🟡 | 挑战、限频、一次性、防枚举和真实PG HTTP测试通过；阿里云短信适配器与6项单测已完成，需真实签名/模板/AccessKey冒烟 |
| G1-02 | Access/Refresh Token | ✅ | 短Token、Refresh旋转、重放撤销设备测试 |
| G1-03 | 设备管理 | ✅ | 设备列表、撤销、推送标识加密/清除；真实推送失效待G5真机 |
| G1-04 | 隐私同意版本 | 🟡 | 同意/撤回、SDK延迟初始化和政策页存在；正式主体与法律文案未完成 |
| G1-05 | 创建家庭 | ✅ | Household+CREATOR Membership同事务，真实HTTP流程通过 |
| G1-06 | 添加/编辑宠物 | ✅ | 创建/编辑/软删除，默认头像不依赖相册；真实HTTP流程通过 |
| G1-07 | 新用户引导 | 🟡 | Android ATD走通登录→家庭→宠物→首计划；3分钟需真实用户计时 |
| G1-08 | 微信登录 | ⏳ | 服务端换码、摘要唯一、绑定和客户端入口已实现；需开放平台应用/签名/Universal Link/真机 |
| G1-09 | Sign in with Apple | ⏳ | JWS、nonce、code exchange、隐藏邮箱subject和绑定测试；需Developer配置/iOS真机 |

G1下一步：用阿里云真实签名/模板/AccessKey冒烟短信发送；拿到微信/Apple账号后按`OAUTH_RUNBOOK.md`联调；真机计时新用户流程。

---

## 4. G2 计划、任务与照护记录

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G2-01 | CarePlan数据模型 | ✅ | 类型、风险、窗口、负责人、时区和数据库约束 |
| G2-02 | 固定时间计划 | ✅ | 每日固定时间，未来14天生成测试 |
| G2-03 | 时间窗口计划 | ✅ | 窗口与计划时区状态计算测试 |
| G2-04 | 周/月/单次 | ✅ | 跨月、月底、闰年和结束日期测试 |
| G2-05 | 任务生成器 | ✅ | 创建/滚动补齐、唯一约束和幂等重跑 |
| G2-06 | 单次覆盖/取消 | ✅ | 今日页创建者和管理员可调整当天单次时间、取消本次。真实HTTP验证幂等重试、取消旧提醒和原时段去重 |
| G2-07 | 暂停/恢复/修改 | ✅ | 服务端只重建未来未触碰任务，历史不重写；Flutter计划管理页可修改名称、时间、窗口和提醒，并暂停/恢复 |
| G2-08 | 完成普通任务 | ✅ | 同requestId 100并发仅一个业务结果；真实HTTP幂等重试 |
| G2-09 | 跳过任务 | ✅ | 原因、状态、审计和时间线区分；真实HTTP及Android模拟器UI验证 |
| G2-10 | 撤销/纠正 | ✅ | REVOKED/SUPERSEDED记录链和状态重算已有真实HTTP测试；同`requestId`纠正双真实事务只产生一套业务结果；今日页可按家庭时区修正完成时间或撤销，并区分原执行人与纠正操作人 |
| G2-11 | 风险等级 | ✅ | 高中低规则，无通用force绕过 |
| G2-12 | ChangeEvent/Outbox | ✅ | 业务、变更、Outbox同事务 |

G2服务端无需重复开发；移动端已补齐完成时间纠正，下一项本地高价值候选是消费单次任务覆盖/取消端点。外部验收在G4/G5/G6/G9的真机、通知、离线和并发矩阵中完成。

---

## 5. G3 今日页与时间线

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G3-01 | 四Tab导航 | ✅ | 今日/时间线/宠物/我的可访问 |
| G3-02 | 今日聚合API | ✅ | 一次请求返回宠物、进度、任务、紧急项、最近动态；真实HTTP流程通过 |
| G3-03 | 宠物切换 | ✅ | petId筛选和缓存隔离实现 |
| G3-04 | 任务卡片 | ✅ | 状态、家庭时区时间、责任人、执行人、图标+文字；UTC设备上的Asia/Shanghai任务实测仍显示08:00～09:00；非终态支持跳过，已完成任务可纠正时间或撤销且不会进入重复完成流 |
| G3-05 | 一键完成/5秒撤销 | 🟡 | 双账号HTTP验证成员本人普通任务快捷撤销、并发幂等及拒绝他人撤销；真机100ms指标待测 |
| G3-06 | 重复提示 | ✅ | 风险分级、原执行人/时间，高风险无直接重复入口 |
| G3-07 | 30天时间线 | ✅ | 稳定游标、各记录类型、权益边界 |
| G3-08 | 计划配置UI | ✅ | 新建支持模板、时间、周期、负责人和提醒偏移；今日页可进入计划管理，编辑并暂停/恢复 |
| G3-09 | Drift缓存 | ✅ | 最近7天和待同步队列；最新执行/主完成记录分别持久化，断网重载不丢失额外执行 |
| G3-10 | 加载/错误/空状态 | ✅ | 重试、权限失效、无任务，不伪造完成 |
| G3-11 | 可访问性基础 | 🟡 | 44pt、Semantics、大字体自动测试；双端读屏人工检查待设备 |
| G3-12 | 深色/高对比 | 🟡 | 主题和非纯红绿表达存在；真机人工对比度待验收 |

G3下一步：在Android/iOS真机记录一键反馈时间、TalkBack/VoiceOver、大字体和高对比矩阵。

---

## 6. G4 家庭成员、邀请与实时协作

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G4-01 | 创建邀请 | ✅ | 有效邀请列表与撤销、凭据摘要和幂等缓存脱敏。真实 HTTP 验证撤销后家庭码和链接均失效 |
| G4-02 | 接受邀请 | ✅ | 预览、确认加入、不重配宠物；ATD和真实HTTP测试 |
| G4-03 | 分享/二维码 | ✅ | 分享链接和QR；修复二维码布局崩溃；不含家庭敏感数据 |
| G4-04 | Membership角色 | ✅ | CREATOR/ADMIN/MEMBER/READ_ONLY权限矩阵 |
| G4-05 | 成员管理 | ✅ | 改角色/移除；被移除后旧令牌拒绝；真实HTTP集成测试验证移除后返回404 |
| G4-06 | 负责人模式 | ✅ | 全体/单人/候选/主备，UI和API校验 |
| G4-07 | 家庭变更序号 | ✅ | `change_seq`、游标接口、真实HTTP有序补齐；快照records查询增加`take: 50`上限防无界加载 |
| G4-08 | Socket.IO提示 | ✅ | 家庭房间只发游标，不发完整数据 |
| G4-09 | 客户端同步触发 | ✅ | 网络恢复、前台恢复、Socket重连触发增量同步；无新事件也补交当前家庭队列；真机切网待验收 |
| G4-10 | 双端协作测试 | ❌ | 需staging、两账号、两真机测95%≤3秒 |

G4下一步：staging上执行两台设备协作脚本，记录每次服务端提交至第二台渲染的延迟分布。

---

## 7. G5 通知闭环

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G5-01 | 通知权限引导 | ✅ | 首计划后申请，首次启动不申请 |
| G5-02 | 推送设备注册 | 🟡 | API/客户端令牌注册与失效存在；真实Registration ID待真机 |
| G5-03 | Notification模型 | ✅ | 状态、接收人、计划时间、唯一dedupe key |
| G5-04 | Outbox分发 | ✅ | Outbox→BullMQ、重试、Worker重启恢复；新增投递重试/幂等单测 |
| G5-05 | 提前/到期提醒 | ✅ | 按计划时区调度逻辑测试；真机投递属G5-11/12 |
| G5-06 | 逾期/升级 | ✅ | 负责人复提醒、管理员升级、完成后停止 |
| G5-07 | 发送前重检 | ✅ | 权限/任务/偏好/去重；终态不发 |
| G5-08 | 普通通知合并 | ✅ | 同分钟同家庭合并，用药不合并 |
| G5-09 | 快捷动作 | 🟡 | Android/iOS动作源码和测试；真实通知动作待真机 |
| G5-10 | 通知偏好 | ✅ | 家庭/宠物/类型；关闭偏好不误注销设备 |
| G5-11 | Android厂商通道 | ❌ | 需JPush+华为/小米/OPPO/vivo账号和真机矩阵 |
| G5-12 | iOS APNs | ❌ | 需Apple Developer、APNs、TestFlight设备和深链 |
| G5-13 | 通知重建 | ✅ | 每6小时扫描未来24小时，去重重建 |

G5下一步：先申请并配置JPush/厂商/APNs，再按前台、后台、锁屏、杀进程和权限拒绝矩阵验证“未完成提醒、完成后停止”。

---

## 8. G6 用药安全与离线冲突

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G6-01 | Medication版本/快照 | ✅ | 不可变版本，剂量修改不改变历史任务 |
| G6-02 | 高风险条件完成 | ✅ | PG 17.10真实50并发1成功/49冲突/1记录 |
| G6-03 | 已完成冲突响应 | ✅ | 稳定码、原执行人和时间 |
| G6-04 | 额外执行 | ✅ | 管理员二次确认、原因、新记录、不覆盖主完成 |
| G6-05 | 中低风险重复 | ✅ | 强提示/追加记录，主状态与次数分离 |
| G6-06 | 本地待同步队列 | ✅ | 首次发送前原子入队、保留原requestId；Dart isolate中断并重开文件库测试通过，仍需真机强停 |
| G6-07 | 普通离线完成 | ✅ | 乐观、重试、正式记录替换和幂等；仅PENDING可取消本机补交，不能代替服务端撤销 |
| G6-08 | 高风险离线提示 | ✅ | 明确未同步，不显示全家已同步 |
| G6-09 | 高风险冲突页 | ✅ | 跨日、切宠及刷新失败时保留双方执行时间；区分提交失败和已完成，不自动追加用药 |
| G6-10 | 权限收回 | ✅ | 清缓存，旧令牌和离线队列拒绝写入 |
| G6-11 | 审计查看 | ✅ | 完成、撤销、纠正、额外执行链；客户端可从今日页发起时间纠正并保留原执行人，按追加记录ID关联并区分执行人与纠正/撤销操作人 |

G6代码和数据库规则已有强证据；仍需G9真机断网/切网/杀进程重复验证。

---

## 9. G7 权益、导出与账号生命周期

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G7-01 | 服务端权益模型 | ✅ | Product/Purchase/Entitlement与服务端判定 |
| G7-02 | 免费版限制 | ✅ | 宠物/成员/计划/历史/药物上限，API强制 |
| G7-03 | 到期降级 | ✅ | 只限新增，不锁已有历史 |
| G7-04 | 内测白名单权益 | ✅ | 内部限时赋权、审计和密钥保护 |
| G7-05 | iOS IAP | ⏳ | StoreKit 2/恢复/JWS验签实现；需App Store商品和沙盒购买/恢复/退款 |
| G7-06 | Android支付ADR | 🟡 | ADR完成，封测使用赋权；提审渠道合同/PaymentProvider未完成 |
| G7-07 | CSV导出 | ✅ | 家庭/宠物/任务/记录，服务端导出；真实HTTP集成测试验证BOM前缀和内容 |
| G7-08 | 删除宠物 | ✅ | 名称确认、软删除、历史和审计保留 |
| G7-09 | 删除家庭 | ✅ | 仅创建者、导出确认、异步删除请求 |
| G7-10 | 注销账号 | ✅ | 创建者约束、设备撤销、异步删除 |
| G7-11 | 设备管理 | ✅ | 查看和撤销，Refresh立即失效 |

G7下一步：App Store Connect创建年度/终身商品并执行沙盒矩阵；Android确认首发渠道后新增ADR补充和适配器。

---

## 10. G8 安全、合规与可观测性

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G8-01 | HTTPS/网络安全 | ⏳ | production强制HTTPS和安全头；需正式域名、证书、代理实测 |
| G8-02 | 服务端授权审计 | ✅ | 横向越权/家庭边界测试 |
| G8-03 | 限流/安全事件 | 🟡 | DB限流和事件测试；真实告警到人待G8-08 |
| G8-04 | 私有对象存储 | ⏳ | S3签名、类型/大小限制源码；需真实私有Bucket策略验证 |
| G8-05 | 第三方SDK清单 | 🟡 | 文档和延迟初始化存在；需真机同意前后抓包比对 |
| G8-06 | 产品埋点 | ✅ | 固定枚举/数值，不接自由文本 |
| G8-07 | 技术指标 | 🟡 | 已提供 Grafana 面板、通知延迟/积压/结果不明指标、24小时重复率及高风险重复告警；需 staging 导入面板、实测 P95 和重复率验证 |
| G8-08 | 告警 | ❌ | 规则/手册存在；需测试告警到真实值守人 |
| G8-09 | 备份恢复 | 🟡 | 本地PG逻辑恢复RTO 0.310秒；需云RDS PITR、加密和生产规模演练 |
| G8-10 | 环境隔离 | ❌ | 规则存在；独立staging/production资源与密钥未创建 |
| G8-11 | 数据保留 | ✅ | 表、文档和Worker清理；边界测试验证保留数据不被误删 |
| G8-12 | 客户端错误上报 | ✅ | 自有固定Schema接口，不接自由文本 |

G8下一步：创建staging云资源，验证HTTPS/Bucket/指标/告警；执行云PITR；完成第三方SDK真机抓包和法律文案核对。

---

## 11. G9 双端质量与封闭测试

| ID | 任务 | 状态 | 证据/下一动作 |
| --- | --- | --- | --- |
| G9-01 | Android设备矩阵 | 🟡 | 既有提交在API35 ATD 2项通过；本轮扩展纠正流程后在Android 16/API 36模拟器2/2通过，HTTP为测试假后端；仍需主流系统及华为/小米/OPPO/vivo真机 |
| G9-02 | iOS设备矩阵 | ❌ | 需最低/当前iOS、TestFlight、登录/任务/推送/购买报告 |
| G9-03 | 弱网/断网 | ❌ | 离线代码/自动测试存在；需真机丢包、断网、切网、重启报告 |
| G9-04 | 并发/幂等 | ✅ | PostgreSQL 17.10通过50个不同请求竞争、100个相同请求重试、双事务纠正及单次改期重试 |
| G9-05 | 性能 | 🟡 | 本机k6预检：30s/300请求/P95=14.37ms/失败率0%（阈值全通过）；仍需staging执行并记录P95 |
| G9-06 | 权限/安全 | ✅ | 越权、过期邀请、旧令牌、签名附件自动测试 |
| G9-07 | 可访问性 | 🟡 | 44pt/大字体/状态图文自动测试；双端读屏/对比人工矩阵待设备 |
| G9-08 | 审核材料 | ❌ | 清单和应用内政策页存在；需主体、客服、截图、演示账号、购买说明 |
| G9-09 | 30户工具包 | ⏳ | 招募/指引/反馈/支持模板存在；真实测试未开始 |
| G9-10 | 产品看板 | ⏳ | SQL覆盖成立指标；需staging真实数据和看板 |
| G9-11 | 灰度/回滚 | ✅ | DB功能开关、作用域、审计和回滚手册 |

G9下一步：完成staging和平台配置后执行设备/网络/性能/审核矩阵，再启动30户14天测试。

---

## 12. 自动化验证清单

### 12.1 已通过

- [x] Node格式检查
- [x] ESLint
- [x] TypeScript typecheck
- [x] 所有Node构建
- [x] API 35 suite / 87 tests（2026-07-26，`RUN_DATABASE_INTEGRATION=1`真实PostgreSQL）
- [x] API 36 suite / 105 tests（含真实数据库集成）
- [x] Worker 7 suite / 31 tests（含领取超时恢复、撤销后重建、发送前重检和合并批次剔除）
- [x] PostgreSQL 17.10空库迁移
- [x] 50个不同请求竞争高风险任务
- [x] 100次相同requestId并发重试
- [x] 真实AppModule HTTP纵向流程
- [x] 测试数据清理回0
- [x] Flutter analyze 0问题
- [x] Flutter单元/Widget 56/56，含v1→v3缓存迁移、用药快照、跨日离线、权限失效、超时重放、审计归因、主记录/额外执行在线及离线分离和版本竞态
- [x] Android 16/API 36模拟器`integration_test` 2/2；纠正场景使用测试假HTTP后端
- [x] Android Debug APK构建/安装/启动（Android 16/API 36模拟器）及既有签名/Manifest权限检查
- [x] PostgreSQL逻辑备份恢复
- [x] API/Worker连接PostgreSQL+Redis DB15冒烟

### 12.2 未通过或未执行

- [x] Hosted GitHub Actions Push流水线全绿（#29883750457）
- [x] Docker Compose全组合在新环境复现（Docker Desktop 4.83 + Compose v5.3.1，PG 17-alpine + Redis 8-alpine 健康通过）
- [x] macOS Hosted Runner iOS无签名构建
- [ ] Android正式Release签名构建
- [ ] Android四家厂商推送矩阵
- [ ] APNs/TestFlight通知和深链
- [ ] 微信/Apple真实登录
- [ ] StoreKit沙盒购买/恢复/退款
- [ ] staging k6性能
- [ ] 双真机3秒同步P95
- [ ] 真机弱网/离线/杀进程
- [ ] 真机SDK合规抓包
- [ ] 告警到人
- [ ] RDS PITR/加密恢复
- [ ] 30户14天封测

---

## 13. 服务端配置清单

“本地有”表示键存在于被忽略的本机`.env`，不代表可用于生产。绝不把实际值复制进Git或本文。

### 13.1 核心运行配置

| 变量 | `.env.example` | 本地`.env` | 生产状态 | 说明 |
| --- | --- | --- | --- | --- |
| `NODE_ENV` | 有 | 有 | 未配置 | 生产必须`production` |
| `API_HOST` | 有 | 有 | 未配置 | 容器通常`0.0.0.0` |
| `API_PORT` | 有 | 有 | 未配置 | 默认3000 |
| `DATABASE_URL` | 有 | 有 | 未配置 | 本地PG可用；需独立RDS URL |
| `REDIS_URL` | 有 | 有 | 未配置 | 本地现有Redis；需独立Tair/Redis，禁止生产使用DB0 |
| `TRUST_PROXY_HOPS` | 有 | 有 | 未验收 | 必须与负载均衡拓扑一致 |
| `ALLOWED_ORIGINS` | 有 | 有 | 未配置 | 正式Web/管理来源白名单；移动原生不等同通配 |
| `LOG_LEVEL` | 有 | 有 | 未配置 | 默认info |

### 13.2 安全密钥

| 变量 | 模板 | 本地 | 生产状态 |
| --- | --- | --- | --- |
| `JWT_ACCESS_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `JWT_REFRESH_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `SMS_CODE_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `INVITATION_TOKEN_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `PUSH_TOKEN_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `PUSH_TOKEN_ENCRYPTION_KEY` | 有 | 有 | 缺生产密钥/KMS注入 |
| `INTERNAL_ADMIN_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `RATE_LIMIT_SECRET` | 有 | 有 | 缺生产密钥/KMS注入 |
| `OAUTH_IDENTITY_SECRET` | 有 | 无 | OAuth启用前必须配置独立密钥 |
| `OAUTH_TOKEN_ENCRYPTION_KEY` | 有 | 无 | OAuth启用前必须配置64位hex独立密钥 |

### 13.3 微信与Apple登录

| 变量 | 模板 | 本地 | 外部依赖 |
| --- | --- | --- | --- |
| `WECHAT_APP_ID` | 注释模板 | 无 | 微信开放平台移动应用 |
| `WECHAT_APP_SECRET` | 注释模板 | 无 | 受控服务端Secret |
| `APPLE_SIGN_IN_CLIENT_ID` | 注释模板 | 无 | Apple App/Service ID |
| `APPLE_SIGN_IN_TEAM_ID` | 注释模板 | 无 | Developer Team |
| `APPLE_SIGN_IN_KEY_ID` | 注释模板 | 无 | Sign in with Apple Key |
| `APPLE_SIGN_IN_PRIVATE_KEY_BASE64` | 注释模板 | 无 | P8私钥，必须密钥存储注入 |

配置规则：微信两项必须一起；Apple四项必须全部存在；任一OAuth启用时必须同时提供独立OAuth哈希/加密密钥。

### 13.4 JPush

| 变量 | 模板 | 本地 | 状态 |
| --- | --- | --- | --- |
| `JPUSH_APP_KEY` | 有占位 | 无 | 缺正式JPush应用 |
| `JPUSH_MASTER_SECRET` | 有占位 | 无 | 缺正式服务端密钥 |

Worker开发环境使用`DevelopmentPushProvider`；真实发送需要JPush配置。移动端还需Dart/Android构建侧同一AppKey。

### 13.5 Apple IAP

| 变量 | 模板 | 本地 | 状态 |
| --- | --- | --- | --- |
| `APPLE_BUNDLE_ID` | 有占位 | 无 | 缺正式Bundle ID |
| `APPLE_APP_ID` | 有占位 | 无 | 缺App Store数字ID |
| `APPLE_ROOT_CA_PATHS` | 有占位 | 无 | 缺部署证书挂载 |
| `APPLE_ALLOW_SANDBOX` | 有 | 无 | staging需true，production按策略 |
| `APPLE_ANNUAL_PRODUCT_ID` | 有占位 | 无 | Seed时读取；缺App Store商品 |
| `APPLE_LIFETIME_PRODUCT_ID` | 有占位 | 无 | Seed时读取；缺App Store商品 |

注意：两个商品ID不是API运行时Zod配置，而是`packages/database/prisma/seed.cjs`在`npm run db:seed`时读取并写入Product表；客户端再从购买配置API取得数据库中的externalId。接手时对照`APPLE-IAP-RUNBOOK.md`检查Seed和App Store商品一致性，不要只填模板。

### 13.6 S3/OSS

| 变量 | 模板 | 本地 | 状态 |
| --- | --- | --- | --- |
| `S3_ENDPOINT` | 有占位 | 无 | 缺私有OSS/S3 endpoint |
| `S3_REGION` | 有占位 | 无 | 缺region |
| `S3_BUCKET` | 有占位 | 无 | 缺私有Bucket |
| `S3_ACCESS_KEY_ID` | 有占位 | 无 | 缺最小权限凭据 |
| `S3_SECRET_ACCESS_KEY` | 有占位 | 无 | 缺受控Secret |
| `S3_FORCE_PATH_STYLE` | 有 | 无 | 按提供方决定 |

还需应用`deploy/s3-lifecycle.json`，验证Bucket无公开访问、签名URL过期、类型/大小限制和删除清理。

### 13.7 短信配置（阿里云 SMS）

阿里云短信适配器已实现（`apps/api/src/auth/aliyun-sms.provider.ts`），使用原生 fetch 调用 Dysmsapi RPC API，零额外依赖。`.env.example` 已包含以下变量：

| 变量 | 模板 | 本地 | 状态 |
| --- | --- | --- | --- |
| `ALIYUN_SMS_ACCESS_KEY_ID` | 有占位 | 需配置 | 缺生产 AccessKey |
| `ALIYUN_SMS_ACCESS_KEY_SECRET` | 有占位 | 需配置 | 缺生产 Secret |
| `ALIYUN_SMS_SIGN_NAME` | 有占位 | 需配置 | 缺正式签名 |
| `ALIYUN_SMS_TEMPLATE_CODE` | 有占位 | 需配置 | 缺正式模板 Code |

Zod 配置使用 `superRefine` 校验四项必须同时配置。production 下有凭据自动启用 AliyunSmsProvider，否则回退 UnconfiguredSmsProvider。

---

## 14. 移动端配置清单

| 配置 | 当前值/状态 | 下一动作 |
| --- | --- | --- |
| 包名 | Android `com.hepet.hepet` | 与最终商店/Apple Bundle统一确认 |
| 版本 | `1.0.0+1` | 每次分发递增build number |
| `HEPET_API_URL` | 默认模拟器本机URL | staging/production构建传HTTPS `/v1` |
| `HEPET_JPUSH_APP_KEY` | 占位/未持久配置 | Dart define与Android环境变量传同一正式AppKey |
| `HEPET_PRODUCTION` | 默认false | 正式包传true |
| `HEPET_WECHAT_APP_ID` | iOS `wechat-not-configured` | 配置正式App ID和URL Scheme |
| `HEPET_WECHAT_UNIVERSAL_LINK` | 未配置 | 配置微信审核通过的Universal Link |
| `HEPET_ASSOCIATED_DOMAIN` | `app.hepet.example`占位 | 配置正式HTTPS域名及AASA |
| Android keystore | 无 | 产品方生成/提供，密钥存储注入四变量 |
| iOS签名 | 无 | Apple Developer证书/Profiles/Xcode配置 |
| APNs | 无 | App ID capability、环境与JPush/APNs配置 |
| StoreKit商品 | 无 | App Store Connect创建、合同/税务就绪 |
| 厂商推送 | 无 | 华为/小米/OPPO/vivo控制台配置 |

当前本机Flutter位于`.tooling/flutter`并通过`H:`虚拟盘访问；Android SDK位于`C:\Users\asus\AppData\Local\Android\Sdk`。`apps/mobile/android/local.properties`包含本机绝对路径且被Git忽略，新机器必须重新生成，不能提交。

---

## 15. 基础设施与账号清单

### 15.1 已有

- [x] 本机WSL PostgreSQL 17.10
- [x] 项目预览Redis 8.8.0 Docker容器健康运行；历史WSL数据目录不得清理
- [x] 本机Flutter 3.44.6、Android SDK/AVD缓存
- [x] Docker Compose定义
- [x] GitHub Actions定义
- [x] Prometheus告警规则
- [x] OSS生命周期模板
- [x] 部署/运维/恢复/封测手册

### 15.2 外部配置状态

- [x] Git远端仓库URL和写权限（`liyimil/HECHONG`）
- [x] 分支保护/Required Checks（`main`严格要求`node`、`flutter-android`、`flutter-ios`，管理员同样受约束）
- [x] Hosted CI成功记录（当前检查使用测试环境变量，不依赖仓库Secrets）
- [x] Docker运行时在当前机器的完整Compose验证（PostgreSQL 17与Redis 8容器健康）
- [ ] staging ECS/容器运行环境
- [ ] staging RDS PostgreSQL
- [ ] staging Tair/Redis
- [ ] staging私有OSS
- [ ] staging HTTPS域名/证书
- [ ] production独立资源组/账号/密钥
- [ ] ACR镜像仓库
- [ ] SLS/云监控Dashboard
- [ ] 告警接收人渠道
- [ ] RDS PITR/加密备份验证
- [ ] JPush应用和Master Secret
- [ ] 华为/小米/OPPO/vivo应用与推送凭据
- [ ] 微信开放平台移动应用
- [ ] Apple Developer/App Store Connect权限
- [ ] Android正式keystore
- [ ] 阿里云短信签名/模板/Provider凭据
- [ ] 正式运营主体/客服/法律文案
- [ ] 30户封测参与者和支持群

---

## 16. 下一位AI可直接领取的任务

### 如果只拿到Git远端

1. 审阅`git status`和密钥扫描。
2. 配置远端，使用受控分支推送。
3. 运行Hosted CI。
4. 修复Linux/macOS/Android Emulator环境差异。
5. 把工作流URL和commit写入`docs/evidence`，更新状态表。

### 如果拿到云账号

1. 创建独立staging资源，不接触production。
2. 注入随机密钥，迁移空库，部署API/Worker。
3. 验证HTTPS、健康、401、BullMQ、私有对象存储。
4. 执行k6、告警测试、逻辑恢复和RDS PITR。
5. 保存资源ID脱敏证据，不提交Secret。

### 如果拿到Android设备/JPush账号

1. 配置正式测试AppKey和厂商通道。
2. 用非生产签名或正式受控签名构建测试包。
3. 执行四厂商前台/后台/锁屏/杀进程/权限拒绝矩阵。
4. 验证高风险通知不直接完成、普通快捷完成和完成后停提醒。
5. 执行双设备同步和弱网/离线矩阵。

### 如果拿到macOS/Apple账号

1. 先跑无签名iOS构建。
2. 配置Bundle、Associated Domains、Apple登录、APNs和微信Universal Link。
3. TestFlight真机登录/任务/通知。
4. 创建StoreKit商品并测购买、恢复、退款和服务端通知。
5. 执行VoiceOver、字体和对比度。

### 如果仍没有外部资源

不要伪造外部完成状态。可以继续做的本地工作包括：

- ~~实现并测试生产短信Provider的适配层~~ ✅ 已完成（阿里云 SMS 适配器 + 单测）
- ~~增强真实PostgreSQL的API纵向测试覆盖跳过、撤销、纠正、成员移除和导出~~ ✅ 已完成（2026-07-26真实PG全量87 tests pass；当前工作树本地91通过/4按环境跳过/95总计，本轮真实HTTP与纠正竞态各`1/1`）
- ~~在本机隔离环境执行短时k6，作为预检但不替代staging~~ ✅ 已完成（30s/300请求/P95=14.37ms/失败率0%）
- ~~验证Docker Compose可重复启动（前提是安全可用的Docker运行时）~~ ✅ 已完成（Docker Desktop 4.83，PG 17-alpine + Redis 8-alpine健康通过）
- ~~审核OpenAPI与Flutter请求/响应契约~~ ✅ 已复审（66个操作中Flutter消费56个；剩余10个含2个非移动端和8个客户端候选缺口；请求DTO已补齐，响应模型仍需逐步显式建模）
- ~~补充自动化的数据残留检查和文档链接检查~~ ✅ 已完成（清理逻辑完备确认）
- ~~OpenAPI spec重新生成校验~~ ✅ 已完成（与源码一致）
- ~~Prisma查询审计~~ ✅ 已完成（无N+1；新增2个复合索引覆盖today和时间线热路径）
- ~~补齐移动端照护记录完成时间纠正~~ ✅ 已完成（确定性幂等键+服务端并发回查、家庭IANA时区、主记录/最新执行在线及离线分离、审计操作人、版本单调合并及未来时间双端拒绝；Flutter 37/37，Android 16/API 36模拟器`integration_test` 2/2）
- [ ] 消费移动端单次任务覆盖/取消端点，补齐“仅修改本次”和“取消本次”用户流程

每项完成后都要运行最窄测试和相关全量检查，更新证据与状态。

---

## 17. 完整目标结束条件

只有以下全部成立，才能把持续目标标记为完成：

- [ ] G0～G9所有P0验收条件有对应范围的证据；
- [ ] Hosted CI全绿且分支受保护；
- [ ] Android和iOS候选包在真实设备通过；
- [ ] 通知、同步、离线和用药安全矩阵通过；
- [ ] StoreKit和计划中的正式支付/权益路径通过；
- [ ] HTTPS、私有存储、告警、备份/PITR和环境隔离通过；
- [ ] 正式法律/审核材料齐全；
- [ ] 30户连续14天测试完成；
- [ ] 产品成立四项标准至少满足三项；
- [ ] `IMPLEMENTATION_STATUS.md`和`RELEASE_ACCEPTANCE.md`没有未解释的P0缺口。

当前显然未满足上述全部条件，因此任务保持活动状态。
