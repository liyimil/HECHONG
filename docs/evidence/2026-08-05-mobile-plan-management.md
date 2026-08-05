# 2026-08-05 移动端计划管理与 Android 构建

## 结论

- 今日页新增任务计划管理入口。
- Flutter可列出现有计划，修改名称、执行时间、时间窗口和三类提醒，并暂停或恢复计划。
- 更新请求携带服务端返回的`expectedVersion`；版本冲突仍由服务端拒绝，不在客户端覆盖。
- 暂停/恢复确认文案明确只影响未来未执行任务，历史记录保持不变。
- 新建计划返回管理页后会主动刷新列表。

## 自动化验证

在`H:\apps\mobile`使用仓库固定的Flutter 3.44.6 / Dart 3.12.2执行：

| 检查 | 结果 |
| --- | --- |
| `dart format lib test` | 通过，0个文件需再次格式化 |
| `flutter analyze --no-pub` | 通过，0问题 |
| `flutter test --no-pub` | 18项全部通过 |
| 新增模型/仓库测试 | 验证计划周期、时间、提醒、暂停状态和版本解析，并捕获PATCH payload确认`expectedVersion` |
| 新增Widget测试 | 验证已暂停状态、恢复入口，以及320逻辑像素宽/2倍字体无布局溢出 |
| `flutter build apk --debug --no-pub` | 通过 |

Android Debug APK：

| 项目 | 值 |
| --- | --- |
| 路径 | `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| 大小 | 199,246,268 bytes |
| SHA-256 | `639083BF8443BA8D8A34D627BC47B44976EC13D2245E07BBF5567BA8CE53795D` |
| 包名/版本 | `com.hepet.hepet` / `1.0.0` / versionCode 1 |
| SDK | min 24 / target 36 / compile 36 |
| 签名 | Android Debug证书；APK Signature Scheme v2验证通过 |
| 权限复核 | 不含定位、电话状态、全应用查询及旧存储权限 |

## PR Android CI 回归修复

PR [#1](https://github.com/liyimil/HECHONG/pull/1) 的`pull_request`运行[#30194420355](https://github.com/liyimil/HECHONG/actions/runs/30194420355)中，`node`和`flutter-ios`成功，`flutter-android`在两条集成场景均失败。失败日志的首个异常为：

```text
LocationNotFoundException: Tried to get location before initializing timezone database
```

集成测试直接构造`HepetApp`，不会经过生产入口`main()`中的`tz.initializeTimeZones()`。测试随后找不到今日任务和进度文本属于页面构建失败后的级联错误。

修复在`integration_test/core_flow_test.dart`中使用与Widget测试相同的`setUpAll(tz.initializeTimeZones)`，不改变生产初始化行为。使用Pixel 7 / Android 16 / API 36 x86_64 AVD执行：

```powershell
flutter test --no-pub integration_test\core_flow_test.dart -d emulator-5554
```

结果为2项全部通过，覆盖创建家庭/宠物/首计划/完成/邀请，以及受邀成员预览并加入家庭。测试结束后已关闭模拟器，`adb devices`为空。Hosted PR复验需在推送后以新Actions运行结果为准。

## 本机 Gradle 隔离说明

用户级`C:\Users\asus\.gradle\init.gradle`会向所有工程注入Maven仓库，与Flutter 3.44.6工具构建的`RepositoriesMode.FAIL_ON_PROJECT_REPOS`冲突。验证时没有修改该用户文件，而是把`GRADLE_USER_HOME`指向仓库已忽略的`.tooling/gradle-user-home`，并复用既有Gradle wrapper与依赖缓存后完成构建。

该问题是本机全局Gradle配置导致，不是应用`settings.gradle.kts`或本轮功能代码引入的回归。CI使用干净环境，不受该用户初始化脚本影响。

## 仍未证明

- 计划管理流程尚未在Android/iOS真实设备上执行人工交互验收。
- 本轮Debug构建不替代正式签名、真实API、推送和应用商店候选包。
- G3的100ms反馈、TalkBack/VoiceOver和真机高对比检查仍属于外部门禁。
