# 移动端构建与真机联调手册

## 固定基线

- Flutter 3.44.6、Dart 3.12.2。
- Android最低API 24、compile/target API 36，包名`com.hepet.hepet`。
- Android构建基线为JDK 17、AGP 8.11.1、Gradle 8.13、Kotlin 2.2.20。
- iOS最低13.0，Bundle ID`com.hepet.hepet`。
- 正式发布前必须由产品方确认最终包名；包名变更会同时影响JPush、APNs、Apple商品和深链。

## 通用命令

```text
flutter pub get
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
```

Windows上的Dart AOT生成器可能无法在包含中文的绝对路径写入临时快照。可临时执行`subst H: <仓库绝对路径>`并从`H:\apps\mobile`运行代码生成；这不移动或复制源码。Pub缓存也应放到同一虚拟盘，否则Kotlin增量编译可能因源码与工程位于不同盘符而失败：

```powershell
subst H: '<仓库绝对路径>'
$env:PUB_CACHE='H:\.tooling\pub-cache'
Set-Location H:\apps\mobile
flutter pub get
```

## Android

2026-07-18已在Windows本机使用Android SDK/Build Tools 36.0.0、NDK 28.2.13676358和CMake 3.22.1构建Debug APK。当前JPush Flutter插件仍在构建脚本中调用`jcenter()`，因此工程暂时使用可兼容该插件且支持API 36的Gradle 8.13/AGP 8.11.1；升级Flutter或Gradle前必须先验证或替换JPush插件。

构建进程需同时把JPush AppKey提供给原生Gradle与Dart：

```powershell
$env:HEPET_JPUSH_APP_KEY='<jpush-app-key>'
flutter build apk --release `
  --dart-define=HEPET_API_URL=https://api.example.com/v1 `
  --dart-define=HEPET_JPUSH_APP_KEY=$env:HEPET_JPUSH_APP_KEY `
  --dart-define=HEPET_WECHAT_APP_ID=$env:HEPET_WECHAT_APP_ID `
  --dart-define=HEPET_PRODUCTION=true
```

正式包必须由CI Secret注入`HEPET_ANDROID_KEYSTORE_PATH`、`HEPET_ANDROID_KEYSTORE_PASSWORD`、`HEPET_ANDROID_KEY_ALIAS`和`HEPET_ANDROID_KEY_PASSWORD`。缺少任一项时Gradle release任务会立即失败，工程不会回退到debug签名。keystore和口令不得进入仓库、Gradle properties、构建日志或工单。

真机至少覆盖华为、小米、OPPO、vivo各一台，并记录前台、后台、锁屏、杀进程、权限拒绝后重开五类结果。

### Android核心流程集成测试

仓库包含`integration_test/core_flow_test.dart`，覆盖创建家庭、宠物和首计划，今日页完成任务，生成邀请，以及受邀成员预览并加入。它必须在Android设备或模拟器上运行，普通`flutter test`不会代替设备执行：

```text
flutter test integration_test/core_flow_test.dart -d <android-device-id>
```

本机基线使用API 35 `aosp_atd` x86_64镜像；Hosted CI通过Android Emulator Runner创建同类设备。Flutter 3.44.6的`integration_test`插件声明动态AndroidX Test版本，工程已在根Gradle脚本固定runner 1.6.2、rules 1.6.1和espresso-core 3.6.1；修改Flutter版本时应重新核对其官方示例并执行在线及`--offline`构建。

构建后必须检查最终合并清单。MVP不得包含定位、电话状态、全应用查询或旧外部存储权限；这些是JPush 6.1.0库清单中的可选声明，应用清单已通过`tools:node="remove"`明确剔除。

## iOS

在macOS安装Xcode与CocoaPods，登录Apple Developer账号，配置正式Team、APNs证书/密钥、Push Notifications capability和App Store商品。代码已区分Debug/Release的`aps-environment`。

```text
flutter build ios --release \
  --dart-define=HEPET_API_URL=https://api.example.com/v1 \
  --dart-define=HEPET_JPUSH_APP_KEY=<jpush-app-key> \
  --dart-define=HEPET_WECHAT_APP_ID=<wechat-app-id> \
  --dart-define=HEPET_WECHAT_UNIVERSAL_LINK=https://app.example.com/wechat/ \
  --dart-define=HEPET_PRODUCTION=true
```

iOS构建还必须把Xcode build setting `HEPET_WECHAT_APP_ID`和`HEPET_ASSOCIATED_DOMAIN`替换为同一正式应用的值；仓库中的`wechat-not-configured`与`app.hepet.example`只是不会泄露凭据的占位。Apple Developer后台需为App ID启用Sign in with Apple和Associated Domains。两种第三方登录的账号、服务端密钥及验证矩阵见[OAuth联调手册](./OAUTH_RUNBOOK.md)。

StoreKit必须在沙箱覆盖年度、终身、恢复、续订、到期、退款和撤销。客户端只提交StoreKit 2 JWS，服务端验证成功后才完成交易并发放家庭权益。

## 深链

代码内测使用`hepet://join?token=...`。公开测试前，在已备案HTTPS域名配置Android App Links与iOS Universal Links，并保留自定义Scheme作为回退。邀请链接不得携带家庭名称、手机号或宠物医疗资料。
