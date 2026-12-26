# 2026-08-05 PR CI 与 main 分支保护

## 结论

- Draft PR [#1](https://github.com/liyimil/HECHONG/pull/1)已触发真实`pull_request`流水线。
- 2026-08-06再次验证提交`4f1798492aae48783f2e03bc703d1a323eae2734`的运行[#31060694287](https://github.com/liyimil/HECHONG/actions/runs/31060694287)，三项全部成功。
- `main`已启用严格Required Checks：`node`、`flutter-android`、`flutter-ios`。
- 管理员同样受分支保护约束；强推和分支删除均禁用。

## PR CI 结果

| Job | 结果 | 耗时 | 覆盖 |
| --- | --- | --- | --- |
| `node` | success | 1分40秒 | PostgreSQL/Redis、迁移、真实数据库集成、`npm run check`、OpenAPI差异 |
| `flutter-android` | success | 8分19秒 | 格式、分析、18项测试、API 35 Android集成测试、Debug APK、包名/target SDK/权限检查 |
| `flutter-ios` | success | 3分58秒 | 分析、18项测试、macOS无签名Debug构建 |

此前运行[#30194420355](https://github.com/liyimil/HECHONG/actions/runs/30194420355)的Android集成测试因测试入口未初始化timezone数据库失败。`integration_test/core_flow_test.dart`增加`setUpAll(tz.initializeTimeZones)`后，本机API 36 AVD两项通过，并在本次Hosted API 35 AVD中再次通过。

## 分支保护响应

通过GitHub Branch Protection API读取`main`当前配置：

```json
{
  "strict": true,
  "checks": ["node", "flutter-android", "flutter-ios"],
  "enforce_admins": true,
  "allow_force_pushes": false,
  "allow_deletions": false
}
```

未配置强制审批人数，避免单维护者仓库形成无法自助合并的门禁；代码合并仍必须通过上述三项检查。

## 边界

- PR目前仍为Draft，本文只证明PR事件、检查和分支保护，不等于功能已合并到`main`。
- Hosted Android/iOS构建不替代正式签名、真机、推送、StoreKit和TestFlight验收。
