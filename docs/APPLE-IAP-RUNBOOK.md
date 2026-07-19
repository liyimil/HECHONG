# Apple 应用内购买配置手册

和宠使用 StoreKit 2 返回的 JWS 交易，并通过 Apple 官方 App Store Server Library 在服务端验证。客户端必须把购买配置接口返回的 `appAccountToken` 传给 StoreKit；服务端验证 token、Bundle ID、App Apple ID、商品 ID、证书链和交易签名后才发放家庭权益。

## 部署配置

1. 在 App Store Connect 创建年度订阅与终身非消耗型商品，并将商品 ID 写入 `APPLE_ANNUAL_PRODUCT_ID`、`APPLE_LIFETIME_PRODUCT_ID` 后执行 `npm run db:seed`。
2. 从 [Apple PKI](https://www.apple.com/certificateauthority/) 下载 Apple Root CA G2/G3 证书，以只读 secret 挂载，并通过 `APPLE_ROOT_CA_PATHS` 配置绝对路径。
3. 配置 `APPLE_BUNDLE_ID` 与数字型 `APPLE_APP_ID`。仅沙箱环境将 `APPLE_ALLOW_SANDBOX` 设为 `true`。
4. App 调用购买配置接口取得商品 ID 与家庭 `appAccountToken`；购买或恢复后把 StoreKit 2 `Transaction.jwsRepresentation` 提交到验证接口。
5. 正式发布前使用 App Store 沙箱完成购买、恢复、续订、到期、退款和撤销用例。

Apple 说明 StoreKit 2 交易使用 JWS 签名，服务端 API 也返回相同格式；新实现应使用 App Store Server Notifications V2。参见 [StoreKit Transaction](https://developer.apple.com/documentation/storekit/transaction)、[App Store Server API](https://developer.apple.com/documentation/appstoreserverapi) 和 [接收 V2 通知](https://developer.apple.com/documentation/AppStoreServerNotifications/receiving-app-store-server-notifications)。

## 安全规则

- 不存储原始 JWS，只保存 SHA-256 摘要。
- 外部交易号全局唯一，同一交易不能绑定第二个家庭。
- 只有家庭创建者能读取购买 token 或提交购买。
- 会员过期或退款只限制新增高级能力，历史记录保持可读。
- 证书路径和 Apple 私钥（若后续调用 Server API）只能通过部署 secret 注入。
