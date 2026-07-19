# 和宠 MVP 开发交接

更新时间：2026-07-19
交接状态：代码候选版已完成本机自动化验证并建立本地Git基线，适合转交至远端托管、Hosted CI、staging和真机验收；**尚不具备公开发布条件**。

## 1. 当前结论

- MVP G0～G9所需的应用、API、Worker、数据库迁移、自动测试、CI定义、部署模板和验收手册均已落入仓库。
- Android优先路线已从“只有源码”推进到“本机Debug APK构建、Manifest校验以及Android 15模拟器核心流程集成测试通过”。
- PostgreSQL 17.10空库迁移和50并发用药防重已在真实数据库执行通过，不再只是待CI脚本。
- PostgreSQL 17逻辑备份已恢复到隔离数据库并完成Schema、关系、所有权与应用角色校验；云RDS PITR仍待外部环境。
- API与Worker已在本机同时连接真实PostgreSQL和隔离Redis DB 15启动，健康检查、401授权边界及BullMQ队列/调度/投递初始化均通过；测试产生的Redis键已清理。
- iOS源码持续保留，但当前Windows环境无法执行Xcode、签名、APNs或TestFlight验收。
- 微信登录与Sign in with Apple已实现服务端验证、账号绑定和客户端入口；真实平台凭据与真机授权仍属外部验收。
- 本地`main`分支已建立根提交`40ad3e5`（`feat: establish Hepet MVP baseline`），提交前已排除本地环境、工具缓存、构建产物和疑似密钥；当前尚未配置远端。
- 当前最重要的下一步不是继续扩展功能，而是将基线推送到受控远端，并让Hosted CI、staging和真实设备给出证据。

完整逐项目状态见[实施状态](./IMPLEMENTATION_STATUS.md)，发布门禁见[发布验收记录](./RELEASE_ACCEPTANCE.md)。

## 2. 本次收尾完成内容

### Android构建

- 安装并校验Android Command-line Tools，接受SDK许可证。
- 安装Android SDK Platform 36、Build Tools 36.0.0、Platform Tools、NDK 28.2.13676358和CMake 3.22.1。
- 将Android构建组合调整为AGP 8.11.1、Gradle 8.13和Kotlin 2.2.20，使旧版JPush Flutter插件可在API 36工程中构建。
- 修复AGP下可空`applicationId`不能直接写入Manifest placeholder的问题，统一使用`com.hepet.hepet`常量。
- CI在构建APK后检查包名、target SDK与禁止权限，防止第三方依赖升级重新引入敏感权限。
- 新增Android `integration_test`，覆盖创建家庭/宠物/首计划、今日完成、生成邀请及受邀加入；本地Android 15 AOSP ATD 2项通过，CI已接入同类模拟器。
- 集成测试发现邀请弹窗二维码的intrinsic layout崩溃；已通过固定二维码布局边界修复并在设备复测通过。
- 固定Flutter `integration_test`引入的AndroidX Test动态依赖，普通APK已通过Gradle离线构建，避免每次联网解析`1.2+`/`3.3+`。
- 构建成功：`apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`。

### 权限合规

最终APK检查曾发现JPush 6.1.0自动合入以下非MVP权限：定位、后台定位、电话状态、查询全部应用、读写旧外部存储。应用层已明确移除并重新构建验证。

最终Debug APK保留的权限为：

- 网络与网络状态；
- Android 13+通知；
- Wi-Fi状态与华为角标；
- Google Play Billing；
- Android动态Receiver保护权限；
- JPush应用私有权限。

### 本机验证证据

| 项目 | 结果 |
| --- | --- |
| APK路径 | `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| APK大小 | 208,721,328 bytes（通用Debug包） |
| SHA-256 | `026396E74DCCEA602D947E4AF2058084A57A608033C376A550F013FCDF89A646` |
| 包名 | `com.hepet.hepet` |
| 版本 | `1.0.0`，versionCode `1` |
| SDK | min 24，compile/target 36 |
| 签名 | Android Debug证书，APK Signature Scheme v2校验通过 |
| 禁止权限 | 定位、电话状态、查询全部应用、读写旧外部存储均不存在 |
| Dart格式 | 48个文件，0个变更 |
| Flutter analyze | 0问题 |
| Flutter test | 9项全部通过 |
| Android integration_test | Android 15 AOSP ATD，2项核心流程全部通过 |
| Node回归 | 本次执行通过：API 32个suite/74项测试（含真实PostgreSQL并发）；Worker 6个suite/8项测试；格式、构建、lint、typecheck通过 |
| PostgreSQL迁移 | 17.10空库完成2个迁移，32张public表，Prisma状态最新 |
| 高风险并发 | 50个不同请求中1个成功、49个均为409/`TASK_ALREADY_COMPLETED`，仅1条有效记录 |
| 请求幂等并发 | 100次相同`requestId`均返回同一业务结果；幂等行、记录、变更、Outbox和审计各1条 |

APK是本地调试证据，不是可发布制品；正式包必须使用产品方Android签名、正式API地址和真实JPush/微信配置重新构建。

## 3. 可复现环境与命令

本机基线：

- Flutter 3.44.6 / Dart 3.12.2
- JDK 17
- Android SDK、Platform和Build Tools 36
- Android Emulator与API 35 AOSP ATD x86_64（集成测试）
- NDK 28.2.13676358
- CMake 3.22.1
- AGP 8.11.1 / Gradle 8.13 / Kotlin 2.2.20
- Ubuntu WSL 22.04 / PostgreSQL 17.10（本地数据库集成验证）
- Redis磁盘包8.8.0；现有运行进程仍为6.0.16且DB 0有既有数据，未在无维护窗口时重启；本项目冒烟使用并清理DB 15

仓库路径含中文时，Windows上使用同一虚拟盘放置工程和Pub缓存：

```powershell
subst H: 'C:\Users\asus\Desktop\github\和宠'
$env:PUB_CACHE='H:\.tooling\pub-cache'
$env:ANDROID_HOME='H:\.tooling\android-sdk'
$env:ANDROID_SDK_ROOT=$env:ANDROID_HOME
$env:HEPET_JPUSH_APP_KEY='<真实或非生产占位AppKey>'
Set-Location H:\apps\mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

`.tooling`是本机工具缓存且已忽略，不应提交。新机器可使用系统安装的Flutter/Android SDK；若仍从中文路径构建，应继续保证`PUB_CACHE`与工程处于同一盘符。

## 4. 关键改动位置

- `apps/mobile/android/settings.gradle.kts`：AGP/Kotlin版本。
- `apps/mobile/android/gradle/wrapper/gradle-wrapper.properties`：Gradle 8.13。
- `apps/mobile/android/app/build.gradle.kts`：稳定的应用ID与JPush placeholder。
- `apps/mobile/android/app/src/main/AndroidManifest.xml`：最小权限覆盖规则。
- `docs/MOBILE_BUILD_RUNBOOK.md`：双端构建和真机联调方式。
- `docs/IMPLEMENTATION_STATUS.md`：逐目标真实状态。
- `docs/RELEASE_ACCEPTANCE.md`：发布证据与外部门禁。

## 5. 已知风险与约束

1. `jpush_flutter 3.4.7`的Android构建脚本仍调用已废弃的`jcenter()`。Gradle 9会直接失败；Flutter 3.44.6也提示未来将不再支持Gradle 8.13。升级工具链前应优先升级、替换或在仓库内可复现地维护JPush插件，不能修改本机Pub缓存充当修复。
2. 当前APK使用占位JPush AppKey和Debug签名，只能证明编译、合并清单和签名结构正确，不能证明推送可达。
3. iOS未在macOS/Xcode环境构建，Apple登录、APNs、StoreKit和TestFlight均无真实证据。
4. PostgreSQL真实迁移和50并发用药防重已在本机通过；Hosted CI仍需复现，k6性能测试仍需staging。
5. WSL中的Redis软件包已升级为8.8.0，但正在运行的旧进程仍为6.0.16，且DB 0存在86个既有键、AOF关闭；不得直接重启或清库。应先确认数据归属、完成可恢复备份并安排维护窗口，再切换到Redis 8进程。
6. 生产短信、微信开放平台、Apple Developer、JPush厂商通道、对象存储、告警、云RDS PITR/备份加密和正式域名都需要产品方账号或云资源。
7. 本地`main`已建立根提交`40ad3e5`，但尚未配置Git远端或形成远端备份。接手者应先确认目标仓库权限和分支保护，再推送该基线；不要把本地`.env`、`.tooling`、APK或构建目录加入版本控制。

## 6. 推荐接手顺序

1. 配置受控Git远端，将本地基线推送到受保护分支；推送前再次确认远端归属和访问权限。
2. 触发`.github/workflows/ci.yml`，复现本机Node、PostgreSQL迁移/50并发和Android结果，并取得iOS首份Hosted CI证据。
3. 建立staging的PostgreSQL、Redis、对象存储、HTTPS域名和服务端密钥，执行迁移及健康检查。
4. 配置Android正式签名、JPush及华为/小米/OPPO/vivo通道，在真机完成前台、后台、锁屏、杀进程和权限拒绝矩阵。
5. 在macOS配置Apple Developer、APNs、Associated Domains、Sign in with Apple和StoreKit沙箱，完成iOS构建与真机矩阵。
6. 验收两设备3秒同步P95、离线冲突、重复用药阻止、完成后停提醒和权限即时收回。
7. 补齐运营主体、正式客服、法律审阅、告警到人和云PITR恢复报告，再启动30户14天封闭测试。

## 7. 交接停止点

本地可自主完成且与Android构建直接相关的工作已收口：源码修复、APK产出、签名检查、Manifest权限审计、Flutter回归和文档均完成。后续高价值步骤需要Git远端、Hosted CI、云资源、平台账号、macOS或真实设备，属于明确的外部交接边界。
