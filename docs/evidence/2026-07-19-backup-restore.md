# PostgreSQL备份恢复演练报告

- 演练日期：2026-07-19
- 操作人/复核人：Codex自动执行；尚无独立人工复核
- 源环境与备份时间点：Ubuntu WSL 22.04 / PostgreSQL 17.10，本地隔离数据库`hepet_drill`，2026-07-19 09:59:10 +08:00
- 隔离恢复环境：同一PostgreSQL实例中的独立数据库`hepet_restored`，未覆盖源库或`hepet_test`
- 公开测试目标RPO / 本次实际RPO：不超过5分钟 / 静态测试数据在备份后无新写入，快照相对RPO为0；不代表云PITR能力
- 公开测试目标RTO / 本次实际RTO：不超过60分钟 / 0.310秒（92,160字节的小型逻辑备份）
- 备份SHA-256：`6b8dfe7b1093cc4a855540804c2df6514c6f5a2d3c4d0679262d876501fd47d5`
- 规范化Schema SHA-256：源库与恢复库均为`983f629fff2d34adfbd1e6cbb82bc6cb4e72965403a3acc4cfc9ecb8bb0695f2`
- Schema/迁移版本：2个迁移完成，Prisma报告`Database schema is up to date`
- 临时资源销毁时间：2026-07-19 10:12:40 +08:00
- 结论：本地逻辑恢复通过；云RDS PITR、备份加密、跨可用区、告警到人和生产规模RTO/RPO待外部验收

## 演练数据

源库从空库执行全部Prisma迁移并运行正式Seed，随后写入完全合成的关系哨兵：

- 1个用户；
- 1个家庭；
- 1条CREATOR成员关系；
- 1只宠物；
- 2个Seed商品；
- 2条已完成迁移。

演练不包含生产数据、真实手机号、真实令牌、药名、备注或附件。

## 备份与恢复

1. 使用PostgreSQL 17 `pg_dump --format=custom`生成一致性逻辑备份。
2. 备份文件权限为`0600 postgres:postgres`，大小92,160字节。
3. 在独立数据库中使用`pg_restore --exit-on-error --no-owner --role=hepet`恢复。
4. 使用应用角色连接恢复库执行`prisma migrate status`。
5. 分别导出源库与恢复库的Schema；PostgreSQL 17会为每次文本导出生成随机的`\restrict`/`\unrestrict`令牌，过滤这两行后逐行无差异且哈希相同。

## 验证结果

| 检查 | 结果 |
| --- | --- |
| 已完成迁移 | 源库2，恢复库2 |
| users | 源库1，恢复库1 |
| households | 源库1，恢复库1 |
| memberships | 源库1，恢复库1 |
| pets | 源库1，恢复库1 |
| products | 源库2，恢复库2 |
| 关系抽查 | `restore-sentinel → restore-household → CREATOR → restore-pet`完整 |
| public表 | 32张，全部由应用角色`hepet`持有 |
| 高风险部分唯一索引 | 恢复后存在且条件一致 |
| 应用角色访问 | Prisma迁移状态查询通过 |
| 明文手机号模式 | 0 |
| 测试设备令牌 | 0 |
| Schema一致性 | 规范化后逐行一致，SHA-256相同 |

## 演练发现与修正

第一次本地恢复使用`postgres`超级用户连接且仅指定`--no-owner`，数据和外键虽然存在，但恢复对象由`postgres`持有，应用角色无法读取`_prisma_migrations`。该结果被判定为失败，没有计入RTO。

第二次恢复显式使用`--role=hepet`，32张public表全部归应用角色所有，Prisma访问成功。Hosted工作流原本直接以`hepet`连接恢复库，所有权路径正确；但工作流把Prisma专用的`?schema=public`URL传给`psql/pg_dump`，已拆分为Prisma URL与标准libpq URL，并新增迁移、行数、关系、所有权和Schema一致性检查。

## 安全与未覆盖项

- 本地备份只验证了文件权限`0600`，没有证明静态加密；生产逻辑备份必须由KMS或受控加密传输/存储保护。
- 本次为逻辑备份恢复，不是连续归档或时间点恢复。
- 本地数据量很小，0.310秒不能外推为生产RTO。
- 未验证跨可用区、备份保留35天、恢复失败告警到人或临时云资源销毁。
- 演练数据库和临时备份已在验证后永久删除，仅保留不含业务数据的报告与哈希。
