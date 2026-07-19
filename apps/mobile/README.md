# 和宠移动端

Flutter 3.44.6 / Dart 3.12.2 双端工程，最低Android API 24、iOS 13。业务源码共用，平台支付和推送通过适配层隔离。

## 本地验证

```text
flutter pub get
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Android模拟器访问本机API时默认使用`http://10.0.2.2:3000/v1`。真机或正式环境必须通过`HEPET_API_URL` Dart define传入HTTPS地址。

## 隐私顺序

1. 首次打开不初始化JPush，不申请通知、相册或相机权限。
2. 用户勾选隐私政策后，本地保存同意版本。
3. 用户创建第一条提醒或主动开启提醒后，才初始化JPush并申请系统通知权限。
4. 拒绝通知不影响今日任务、时间线和离线记录。

完整构建、签名和外部凭据说明见`docs/MOBILE_BUILD_RUNBOOK.md`。
