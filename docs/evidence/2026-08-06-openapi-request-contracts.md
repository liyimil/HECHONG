# 2026-08-06 OpenAPI请求契约与移动端消费复审

## 结论

- 修复前`docs/openapi.json`包含39个DTO schema，但39个全部是无字段的空对象。
- API改用Nest CLI标准TypeScript编译器和`@nestjs/swagger`插件后，生成文件包含41个非空DTO schema。
- 生成器现在会主动拒绝任何空的`*Dto` schema，CI既有OpenAPI差异检查因此同时成为契约完整性门禁。
- 当前OpenAPI有65个HTTP操作；按HTTP方法和规范化路径对照Flutter源码，客户端消费52个，剩余13个。

## 请求Schema抽查

| DTO | 已生成约束 |
| --- | --- |
| `CorrectCareRecordDto` | 5个必填字段、UUID、任务版本下限、原因和来源枚举 |
| `CreateCarePlanDto` | UUID、名称长度、任务/风险/周期枚举、时间格式、提醒范围、星期数组约束 |
| `CreateAnalyticsEventDto` | 事件/平台枚举、应用版本格式、嵌套白名单属性DTO |

本机执行`npm run check`通过：API 35个suite中的33个执行成功、2个数据库集成suite按环境条件跳过，共84项通过、3项跳过；Worker 7个suite/20项通过。使用CI测试变量重新运行OpenAPI生成成功，41个DTO schema中空对象数量为0。

## Flutter未消费操作

不应由移动端消费：

- `GET /v1/health`
- `PUT /v1/internal/feature-flags/{key}`

仍需按产品流程决定或补齐的11个客户端候选操作：

- 任务实例：列表、单次覆盖/取消
- 照护记录：纠正
- 权益：家庭权益查询
- 用药：列表、创建不可变新版本
- 邀请：撤销未使用邀请
- 附件：上传意图、上传完成、签名下载
- 可观测性：客户端错误上报

计划列表/更新与任务跳过已经被Flutter消费，因此2026-07-22证据中的旧端点组成不再适用；总数仍为13只是新增消费与复审分类后的巧合。

## 边界

- 本次补齐的是请求DTO schema。多数成功响应仍由Service直接返回，尚未通过显式响应DTO和`ApiOkResponse`/`ApiCreatedResponse`系统建模。
- 端点已被源码引用不等于真实设备、弱网或staging链路已经验收；外部门禁状态不变。
- 未消费操作不自动等于P0缺陷；健康检查和内部管理明确不属于移动端，其余操作需以实施计划中的用户流程和验收条件排序。
