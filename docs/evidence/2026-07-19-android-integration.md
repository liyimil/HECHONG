# Android核心流程集成测试证据

执行时间：2026-07-19（Asia/Shanghai）

## 环境

- Flutter 3.44.6 / Dart 3.12.2
- Android Emulator 36.4.10
- Android 15 / API 35 AOSP ATD x86_64
- AVD：`hepet_ci_api35`
- 硬件加速：WHPX可用

测试使用真实`HepetApp`、GoRouter、Riverpod Controller/Repository、Dio请求层和Drift内存数据库。仅外部HTTP响应由测试内受控后端替代；测试不使用真实账号、推送凭据或本机业务数据。

## 通过场景

1. 已登录但未选择家庭的用户进入初始化页。
2. 创建家庭、宠物“团子”和早餐计划。
3. 自动进入今日页，点击任务并验证进度从0/1更新为1/1。
4. 进入“我的”，生成邀请二维码和六位家庭码。
5. 另一名已登录用户使用家庭码预览家庭与宠物。
6. 确认加入后会话保存家庭ID并直接进入今日页。

最终命令结果：2项测试全部通过。

## 测试发现并修复的问题

### 邀请二维码弹窗布局崩溃

首次完整运行在`SettingsPage`邀请弹窗触发Flutter渲染断言：`LayoutBuilder does not support returning intrinsic dimensions`。原因是`QrImageView`内部使用`LayoutBuilder`，直接作为`AlertDialog`内容参与固有尺寸计算。修复为使用180×180的固定`SizedBox`约束二维码；设备复测后两项流程通过。

### AndroidX Test动态版本影响普通构建

加入Flutter SDK的`integration_test`插件后，普通APK构建会解析`androidx.test:runner:1.2+`、`rules:1.2+`和`espresso-core:3.3+`。网络元数据请求失败时，普通应用构建也会失败。工程按Flutter 3.44.6示例固定为runner 1.6.2、rules 1.6.1和espresso-core 3.6.1，并验证：

- 普通Debug APK在线构建成功；
- `:app:assembleDebug --offline`成功；
- 依赖解析结果无动态版本失败；
- 固定版本后Android集成测试仍为2/2通过。

## 普通APK复验

- 路径：`apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`
- 大小：208,721,328 bytes
- SHA-256：`026396E74DCCEA602D947E4AF2058084A57A608033C376A550F013FCDF89A646`
- 包名：`com.hepet.hepet`
- compile/target SDK：36
- 定位、电话状态、全应用查询和旧外部存储禁止权限：0项

上述结果是Android模拟器与本地Debug构建证据，不替代华为、小米、OPPO、vivo真机推送、后台行为和正式签名验收。
