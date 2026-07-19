# 生产运行手册

## 环境隔离

- staging 与 production 使用不同账号/项目、VPC、PostgreSQL、Redis、Bucket、域名、短信/推送/支付凭据和内部管理密钥。
- production 数据不得复制到 staging；排障样本只能使用生成数据或完成去标识化的数据。
- API 在 production 拒绝明文 HTTP，仅信任配置数量的反向代理；TLS 终止层要求 TLS 1.2 以上。
- `.env` 仅是字段示例，正式密钥从部署 Secret 注入，禁止进入镜像、Git、日志和工单。

## 指标与告警

Prometheus 使用管理密钥抓取 `/v1/internal/metrics`。首批告警规则：

- API 5xx 比例 5 分钟超过 2%；
- API P95 超过 2 秒持续 10 分钟；
- Outbox 积压超过 100 或最老事件超过 5 分钟；
- 失败通知增加，或到期通知发送延迟 P95 超过 60 秒；
- 删除请求进入 `BLOCKED`；
- 任务投影连续两轮失败；
- PostgreSQL 连接、磁盘、复制延迟或备份失败。

告警必须发送到明确的值守渠道；上线前执行一次测试告警并在演练报告记录到达时间与处理人。

## 数据库备份与恢复

1. 使用托管 PostgreSQL 的连续归档/PITR，并每日生成加密逻辑备份；目标保留 35 天。公开测试目标为RPO不超过5分钟、RTO不超过60分钟，最终以所选云服务能力和演练结果确认。
2. 每月至少把最新备份恢复到隔离的新数据库，不覆盖 staging/production。
3. 执行迁移校验、表行数抽查、随机家庭任务/记录关联校验和登录令牌不可明文检查。
4. 记录备份时间点、恢复开始/结束、RPO、RTO、校验结果和销毁临时资源的时间。
5. 恢复失败立即告警；修复后必须重新演练，不能用“备份文件存在”替代可恢复证明。

2026-07-19已完成本地PostgreSQL 17逻辑备份到隔离数据库的真实恢复演练，见[`evidence/2026-07-19-backup-restore.md`](./evidence/2026-07-19-backup-restore.md)。该结果不替代托管RDS的PITR、备份加密、跨可用区和生产规模RTO/RPO演练；首次部署前仍须附云环境报告。

## 高风险能力开关与回滚

`EXTRA_EXECUTION` 控制已完成任务的额外执行入口。数据库没有覆盖记录时默认开启；覆盖优先级为用户、家庭、环境全局。所有变更写入 `feature_flags` 和 `audit_logs`，接口仅接受 `INTERNAL_ADMIN_SECRET`。

紧急全局关闭示例（密钥只从部署 Secret 注入，不写入命令历史或工单）：

```http
PUT /v1/internal/feature-flags/EXTRA_EXECUTION
X-Internal-Admin-Secret: <secret>
Content-Type: application/json

{
  "requestId": "<uuid>",
  "enabled": false,
  "scope": "GLOBAL"
}
```

家庭或用户灰度使用 `scope`=`HOUSEHOLD`/`USER` 并传对应 `scopeId`。恢复时使用新的 `requestId` 将同一作用域设为 `enabled: true`。操作后必须验证：普通完成仍可用、额外执行返回 `FEATURE_TEMPORARILY_DISABLED`、审计记录存在、值守人已知悉。
