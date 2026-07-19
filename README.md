# 和宠

和宠是一款面向多人养宠家庭的实时照护协作工具。当前仓库处于MVP实施阶段。

## 仓库结构

```text
apps/api       NestJS HTTPS API
apps/worker    NestJS后台任务进程
apps/mobile    Flutter客户端（Android与iOS）
packages/database  Prisma Schema与数据库客户端
docs           产品架构、技术选型和实施计划
```

## 本地要求

- Node.js 24 LTS
- npm 11
- Docker Desktop或等效Docker运行时
- Flutter稳定版（Android和iOS客户端）

## 启动Node侧工程

1. 将`.env.example`复制为`.env`并替换开发密钥。
2. 启动PostgreSQL和Redis：`docker compose up -d`。
3. 安装依赖：`npm ci`。
4. 生成Prisma客户端：`npm run db:generate`。
5. 启动API：`npm run dev:api`。
6. 启动Worker：`npm run dev:worker`。

API健康检查位于`GET /v1/health`，非生产环境OpenAPI位于`GET /docs`。

## 验证

```powershell
npm run check
cd apps/mobile
flutter analyze
flutter test
```

CI还会在真实PostgreSQL上执行50并发高风险完成测试、构建Android调试APK，并在macOS无签名构建iOS应用。

## 移动端配置

- API：`--dart-define=HEPET_API_URL=https://api.example.com/v1`
- JPush Dart初始化：`--dart-define=HEPET_JPUSH_APP_KEY=...`
- Android原生JPush：构建进程同时设置`HEPET_JPUSH_APP_KEY`环境变量。
- 正式环境：`--dart-define=HEPET_PRODUCTION=true`
- 微信登录：`--dart-define=HEPET_WECHAT_APP_ID=...`；iOS另传`HEPET_WECHAT_UNIVERSAL_LINK`并配置同值的原生URL Scheme/Associated Domain。

JPush只在用户同意隐私政策且主动开启第一条提醒后调用`setup`和申请通知权限。生产构建、推送、StoreKit及真机验收见[移动端构建手册](./docs/MOBILE_BUILD_RUNBOOK.md)。

微信与Apple登录默认关闭；只有服务端完整配置供应商凭据且客户端包包含对应公开配置时才显示入口。服务端校验和外部账号步骤见[OAuth联调手册](./docs/OAUTH_RUNBOOK.md)。

实施范围与验收条件见[实施计划](./docs/IMPLEMENTATION_PLAN.md)。
逐项完成度、自动化证据与外部门禁见[实施状态](./docs/IMPLEMENTATION_STATUS.md)。
交给新AI或工程师继续时，先阅读[完整交接文档](./docs/HANDOFF.md)和[任务与配置清单](./docs/TASK_CHECKLIST.md)。
