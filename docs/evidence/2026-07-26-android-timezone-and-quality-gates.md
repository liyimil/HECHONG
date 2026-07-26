# 2026-07-26 Android 家庭时区修复与主工作树质量门禁

## 结论

- 主工作树 Android Debug APK 已在 Android 16 / API 36 模拟器安装并启动。
- 模拟器系统时区为 UTC；家庭时区为 `Asia/Shanghai`。服务端 UTC 时间 `00:00Z–01:00Z` 在今日页正确显示为 `08:00–09:00`，不再错误显示设备本地时间。
- API 健康检查返回 `ok`，启动后的 logcat 未发现 Flutter、网络或崩溃错误。
- 今日页已通过真实 API 跳过早餐任务，页面显示`已跳过`，时间线显示`跳过了 · 早餐`。
- 实际停止并重启 API 后，Socket 自动恢复，logcat 中没有`WebSocketConnectionClosed`、`E/flutter`或`FATAL EXCEPTION`。
- 该结果是 Android 模拟器证据，不替代文档要求的厂商真机、真实推送、弱网和双设备验收。

## 修复范围

- 新增统一的 IANA 家庭时区格式化函数 `apps/mobile/lib/core/time/household_time.dart`。
- App 启动时初始化 `timezone` 数据库。
- 今日页任务窗口、完成记录、审计记录、最近动态、离线冲突和刷新时间统一按 Today API 返回的家庭时区展示。
- 新增“设备处于 UTC、家庭处于 Asia/Shanghai”Widget 回归测试。
- 今日任务卡新增“跳过本次”入口、四类跳过原因和终态操作保护；请求携带`requestId`与`expectedVersion`。
- Socket.IO 使用受控 WebSocket connector，使对端已经关闭时的重复`close`保持幂等；其他异常仍会向上抛出。
- 新增跳过入口/终态保护和 WebSocket 关闭行为回归测试。

## Flutter 与 Android 证据

| 检查 | 结果 |
| --- | --- |
| Flutter | 3.44.6 / Dart 3.12.2 |
| `dart format lib test` | 通过，0个文件需修改 |
| `flutter analyze` | 通过，0问题 |
| `flutter test` | 14项全部通过 |
| Android构建 | `flutter build apk --debug`通过 |
| Android运行环境 | Android 16 / API 36 x86_64模拟器 |
| APK路径 | `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| APK大小 | 199,216,726 bytes |
| APK SHA-256 | `920E8A8FB3E83B488E177EC6481EE9C0B477343ECFF396BD90BA7E856A37482D` |
| 安装 | `adb install -r`返回`Success` |
| 网络 | `adb reverse tcp:3000 tcp:3100`，API健康为`ok` |
| 运行结果 | 今日页显示`Fufu · 08:00–09:00`并可跳过本次；时间线正确显示跳过事件；API断开/恢复后无`E/flutter`、`WebSocketConnectionClosed`或`FATAL EXCEPTION` |

首次从中文路径与 `H:` 映射混合构建时，旧生成物使 `compressDebugAssets` 出现重复条目；执行 `flutter clean` 后冷构建成功。静态分析必须从 `H:\apps\mobile` 执行，以规避 Windows 下分析服务器处理中文工作区路径的已知消息解析异常。

## Node、数据库与契约证据

使用独立数据库 `hepet_verify_20260726`，没有修改模拟器正在使用的预览数据。

| 检查 | 结果 |
| --- | --- |
| Node / npm | Node 24.15.0 / npm 11.12.1 |
| 空库迁移 | PostgreSQL 17容器成功应用3个迁移 |
| `RUN_DATABASE_INTEGRATION=1 npm run check` | 通过 |
| API Jest | 35个suite / 87项测试全部通过 |
| Worker Jest | 7个suite / 20项测试全部通过 |
| 格式、ESLint、TypeScript、四包构建 | 全部通过 |
| OpenAPI生成后差异检查 | `docs/openapi.json`无差异 |
| 数据库Schema漂移 | `prisma migrate diff --from-url ... --to-schema-datamodel ... --exit-code`返回无差异 |

本机工具目录 `.appmanager/` 已加入 `.gitignore` 和 `.prettierignore`，避免本机配置被误提交或干扰根级格式门禁。

## 尚未证明的门禁

- Android厂商真机与真实JPush通知矩阵。
- 两台真实设备同步P95不超过3秒。
- 真机断网、切网和杀进程离线恢复。
- iOS签名、TestFlight、APNs和StoreKit沙盒。
- staging HTTPS、私有OSS、告警、RDS PITR及30户14天封测。
