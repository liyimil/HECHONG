# 真实依赖启动冒烟证据

执行时间：2026-07-19 10:25～10:27（Asia/Shanghai）

## 范围

- API：`node apps/api/dist/main.js`
- Worker：`node apps/worker/dist/main.js`
- PostgreSQL：17.10，数据库`hepet_test`
- Redis：运行进程6.0.16，隔离逻辑库DB 15

## 结果

1. API进程成功启动，`GET /v1/health`返回`{"status":"ok","service":"api"}`。
2. 未携带令牌访问`GET /v1/devices`返回HTTP 401，公开健康检查未破坏授权边界。
3. Worker成功连接PostgreSQL和Redis，日志确认以下组件就绪：
   - Notification delivery worker
   - BullMQ notification queue
   - Notification scheduler
   - Worker process
4. Redis DB 15由0个键产生2个BullMQ元数据键：`meta`和`stalled-check`，证明队列连接真实建立。
5. API与Worker测试进程停止后，只对预先确认为空且专用于本次测试的DB 15执行`FLUSHDB`；DB 15恢复为0个键，DB 0保持86个键不变。

## Redis版本说明

WSL中的Redis磁盘包已由6.0升级为8.8.0，但既有服务进程未重启，运行版本仍为6.0.16。由于DB 0存在86个既有键且AOF关闭，本次验证没有重启服务，避免影响未知既有数据。BullMQ同时给出了“建议最低Redis 6.2”的警告，因此该结果证明真实依赖链路可启动，但不替代Redis 8正式运行验收。

安全切换建议：先确认DB 0数据归属和RDB状态，完成可恢复备份，在维护窗口停止旧进程、启动8.8进程，再校验`INFO server`、持久化配置和应用队列。
