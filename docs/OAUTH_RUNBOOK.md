# 微信与 Apple 登录联调手册

本手册区分“代码可用”和“平台验收完成”。仓库不包含App Secret、Apple `.p8`私钥、正式签名或账号资料；未取得平台账号时，手机号登录保持可用，第三方按钮不显示。

## 服务端安全边界

- 客户端只提交微信一次性授权码，服务端使用`WECHAT_APP_SECRET`换取并再次校验access token；本地只保存`provider + HMAC(OpenID)`，不保存OpenID明文。
- Apple客户端先从`POST /v1/auth/oauth/apple/nonce`取得5分钟一次性nonce。服务端校验Apple公钥签名、`RS256`、issuer、audience、过期时间、nonce，并用authorization code调用Apple token endpoint。
- Apple稳定`sub`是账号标识；真实邮箱、隐藏邮箱、姓名和手机号都不参与自动合并。
- Apple refresh token使用AES-256-GCM加密后保存。供应商私钥和App Secret只允许从部署Secret注入。
- 外部身份已属于其他用户时禁止绑定；没有手机号且只剩一个外部身份时禁止解绑最后一种登录方式。

## 服务端配置

微信必须成对配置：

```text
WECHAT_APP_ID=...
WECHAT_APP_SECRET=...
```

Apple四项必须同时配置：

```text
APPLE_SIGN_IN_CLIENT_ID=com.hepet.hepet
APPLE_SIGN_IN_TEAM_ID=...
APPLE_SIGN_IN_KEY_ID=...
APPLE_SIGN_IN_PRIVATE_KEY_BASE64=<完整p8文件的base64>
```

通用身份摘要与供应商token加密键：

```text
OAUTH_IDENTITY_SECRET=<至少32位独立随机值>
OAUTH_TOKEN_ENCRYPTION_KEY=<64位十六进制，即32字节>
```

任一供应商只配置部分字段时API启动失败；完全不配置时该登录方式返回`false`且客户端隐藏入口。

## 微信开放平台

1. 创建移动应用并确认Android包名、正式签名MD5、iOS Bundle ID。
2. Android构建同时传`--dart-define=HEPET_WECHAT_APP_ID=...`；用正式keystore安装真机包。
3. iOS将Xcode build setting `HEPET_WECHAT_APP_ID`改为同一App ID，配置URL Scheme；设置已备案HTTPS Universal Link和Associated Domains，并传`HEPET_WECHAT_UNIVERSAL_LINK`。
4. 测试同一微信在Android和iOS重复登录返回同一和宠账号；取消、无微信、授权码过期、服务端超时均应显示错误且保留手机号入口。

## Sign in with Apple

1. 在Apple Developer为`com.hepet.hepet`启用Sign in with Apple，创建Sign in with Apple Key并安全保存一次性下载的`.p8`。
2. 确认客户端Bundle ID与服务端`APPLE_SIGN_IN_CLIENT_ID`完全一致；为Runner签名启用对应entitlement。
3. 使用TestFlight或开发签名真机覆盖：真实邮箱、隐藏邮箱、第二次登录不再返回姓名、取消、nonce重放、code重放和账号绑定冲突。
4. 若将来转移Apple Developer Team，必须在迁移窗口按Apple规则迁移用户subject，不得以邮箱重新匹配。

## 验收证据

每个平台记录应用版本、包签名、设备/系统、测试账号类型、时间、操作者和脱敏截图。没有正式平台回包与双端真机结果时，实施状态只能写“源码就绪”，不能写“外部验收通过”。
