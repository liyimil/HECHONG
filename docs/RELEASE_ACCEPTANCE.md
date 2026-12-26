# MVP发布验收记录

更新时间：2026-12-24。状态分为“自动化通过”“源码就绪待外部验收”“未验收”，禁止把模拟结果写成真机通过。

## 当前自动化证据

| 能力 | 证据 | 状态 |
| --- | --- | --- |
| PR CI与分支保护 | 已提交基线中，PR [#1](https://github.com/liyimil/HECHONG/pull/1)在提交`4f17984`上的运行[#31060694287](https://github.com/liyimil/HECHONG/actions/runs/31060694287)三项全绿；`main`严格要求`node`、`flutter-android`、`flutter-ios`，管理员同样受保护并禁止强推/删除 | 既有托管门禁通过；本轮纠正变更尚无Hosted CI |
| OpenAPI请求契约 | 66个操作、41个非空DTO schema；Flutter消费56个，剩余10个含2个非移动端操作和8个客户端候选；`performedByUserId`生成UUID契约并明确说明为`WRONG_ACTOR`时条件必填 | 自动化通过；响应模型仍需逐步显式建模 |
| Node格式、类型、单测、构建 | 2026-12-25独立PostgreSQL全量检查通过（API 105项、Worker 31项） | 本机通过 |
| 通知积压与延迟 | PostgreSQL 17.10 + 模拟通道：首次失败后原计划时间不变，退避截止前1毫秒不重发，到点发送成功后清除退避时间。真实 HTTP 指标测试验证积压1、结果不明1、单条样本延迟90秒。重复完成返回409，拦截计数增加，普通及高风险重复主记录均为0。面板13个图表和10条规则通过文件解析及指标名核对 | 未在 Grafana / Prometheus 实例导入，未验证告警到人或设备送达 |
| Worker重启恢复 | PostgreSQL 17.10，两个 Worker 实例并发执行同一轮：过期 CLAIMED 仅调用模拟推送一次，过期 SENDING 变为 FAILED / DELIVERY_UNKNOWN，新鲜 CLAIMED 不变 | 非厂商真机验收 |
| API纵向HTTP闭环 | 真实NestJS AppModule、Guard、Prisma和PostgreSQL完成两账号短信登录、家庭/宠物/计划、今日、幂等完成、时间线、邀请加入和游标增量同步；仅替换外部短信发送Provider | 本机自动化通过；移动真机到staging的端到端仍待验收 |
| Flutter静态检查、组件与Android集成测试 | `flutter analyze`零问题；56/56项单元/Widget测试通过，含用药快照、超时重放、跨日离线、审计归因、主记录/额外执行分离、控制器/Drift版本竞态及v1→v3缓存迁移。2026-08-07在Android 16/API 36模拟器执行2/2项`integration_test` | 模拟器为历史结果，不覆盖此次用药及重连改动；厂商真机待验收 |
| 移动端照护记录纠正 | 今日页可将“原记录有误”分流为纠正时间或撤销；纠正携带确定性幂等键和当前版本，服务端并发输家回查已提交结果；`latestRecord`/`primaryRecord`分离，审计区分执行人和操作人，内存与Drift均不会被过期版本降级 | 本机自动化与真实PG定向通过；未证明真实移动网络、staging或真机链路 |
| 纠正并发与真实HTTP | 双真实PostgreSQL事务同时越过首次幂等查询，输家二次回查并返回同一响应，record/idempotency/change/audit/outbox均仅1套；真实AppModule MVP HTTP流程通过 | 本机真实PostgreSQL定向`1/1` + HTTP`1/1`通过 |
| PostgreSQL空库迁移 | PostgreSQL 17隔离空库执行8个迁移；迁移后数据库与当前Prisma Schema差异为零 | 本机自动化通过 |
| 高风险数据库并发 | PostgreSQL 17.10执行50个不同请求；1个成功、49个均为409/`TASK_ALREADY_COMPLETED`，仅1条有效完成记录 | 本机自动化通过 |
| 请求幂等数据库并发 | PostgreSQL 17.10并发提交100次完全相同的`requestId`和请求体；100个响应结构相同，幂等行、有效记录、ChangeEvent、Outbox和AuditLog均各1条 | 本机自动化通过 |
| 数据库逻辑备份恢复 | PostgreSQL 17备份恢复到隔离数据库，迁移/行数/关系/对象所有权/Schema一致，应用角色可访问；RTO 0.310秒 | 本机自动化通过；云PITR待验收 |
| API/Worker真实依赖启动 | API和Worker连接PostgreSQL 17及隔离Redis完成冒烟；当前Android预览使用健康的Redis 8.8.0 Docker容器；健康检查返回`ok`，保护接口返回401，BullMQ队列、调度器和投递消费者就绪 | 本机自动化通过；staging独立资源仍待验收 |
| Android/iOS持续构建 | 2026-08-05本机Android Debug APK构建并通过包/签名/权限复核；已提交基线`4f17984`的PR运行[#31060694287](https://github.com/liyimil/HECHONG/actions/runs/31060694287)中Android集成/APK与macOS iOS无签名Debug构建全绿 | 既有双端Hosted构建通过；本轮纠正变更尚未托管复验，正式签名与真机仍待验收 |
| Android权限最小化 | 最终APK仅保留网络、通知、角标、支付和JPush必要权限；定位、电话状态、全应用查询和旧存储权限均不存在，CI会检查最终APK防止依赖升级回归 | 自动化通过 |
| 权限边界 | 授权边界静态测试及各服务权限测试 | 自动化通过 |
| 完成后停止通知 | 任务事务取消+Worker发送前重检测试 | 自动化通过 |
| 高风险能力回滚 | `EXTRA_EXECUTION` 环境/家庭/用户三层开关、内部密钥、审计及服务测试 | 自动化通过 |
| 隐私撤回 | 服务端撤回留痕、清除推送标识；客户端停止SDK并清除会话 | 自动化通过 |
| 计划提醒与责任分配 | 日/周/月/单次、结束日期、四种负责人模式、计划级提醒；Flutter可列出现有计划，修改名称/时间/窗口/提醒并暂停或恢复 | 自动化通过 |

## 必须由外部环境完成

| 验收项 | 所需条件 | 当前状态 |
| --- | --- | --- |
| Android真机启动与厂商推送 | Android SDK、正式签名、极光及厂商账户、至少4台设备 | 未验收 |
| iOS真机/APNs/TestFlight | macOS/Xcode、Apple Developer、APNs、测试设备 | 未验收 |
| StoreKit沙箱购买/恢复/退款 | App Store Connect商品、沙箱账号、Apple根证书配置 | 未验收 |
| 两台设备3秒同步P95 | 两个真实账号、两台设备、staging WebSocket | 未验收 |
| 弱网、切网、杀进程离线队列 | 真机网络整形工具 | 未验收 |
| 生产HTTPS、告警到人、云PITR恢复 | 域名、云资源、值守渠道、加密备份仓库 | 未验收；本地逻辑恢复已通过 |
| 14天30户封闭测试 | 招募家庭与支持渠道 | 未验收 |
| 法律主体与正式客服渠道 | 实际运营主体、已验证邮箱、律师审阅后的隐私政策/协议 | 未验收 |

公开测试门禁：上表不得存在P0安全、数据丢失、权限、重复用药或错误通知项未验收；外部结果须填写设备、版本、时间、操作者和证据链接。
