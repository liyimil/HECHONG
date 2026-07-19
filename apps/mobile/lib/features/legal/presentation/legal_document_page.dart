import 'package:flutter/material.dart';

enum LegalDocument { privacy, terms }

class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({required this.document, super.key});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final privacy = document == LegalDocument.privacy;
    final sections = privacy ? _privacySections : _termsSections;
    return Scaffold(
      appBar: AppBar(title: Text(privacy ? '和宠隐私政策' : '和宠用户协议')),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              privacy ? '和宠隐私政策' : '和宠用户协议',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text('版本：2026-07-18 · 生效日期：2026-07-18'),
            const SizedBox(height: 20),
            for (final section in sections) ...[
              Text(
                section.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(section.body),
              const SizedBox(height: 18),
            ],
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              '联系渠道：正式发布前需将 support@hepet.example 替换为已验证的客服邮箱，并在应用商店页面同步公开。',
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalSection {
  const _LegalSection(this.title, this.body);
  final String title;
  final String body;
}

const _privacySections = [
  _LegalSection(
    '1. 我们处理的信息',
    '为提供账号、家庭协作和照护记录服务，我们处理手机号的不可逆摘要、昵称、登录设备、家庭与成员关系、宠物基础资料、任务、用药剂量、用户主动填写的备注及附件。自由文本、药物备注和附件原文不会进入普通日志或产品埋点。',
  ),
  _LegalSection(
    '2. 使用目的与最小必要',
    '上述信息仅用于登录安全、同步家庭任务、发送用户主动创建的提醒、避免重复执行、导出数据和履行安全审计。拒绝通知、相册或相机权限不影响核心记录功能；权限只在对应功能被主动使用时申请。',
  ),
  _LegalSection(
    '3. 第三方 SDK',
    '在用户同意本政策且主动开启提醒后，应用才初始化极光推送，用于发送任务提醒。已关闭 IMSI、MAC、Wi‑Fi、BSSID、SSID、IMEI、蜂窝和定位采集开关。iOS 购买使用 Apple StoreKit；相关交易凭证仅用于服务端验证权益。',
  ),
  _LegalSection(
    '4. 存储、共享与安全',
    '业务接口使用 HTTPS；令牌和推送标识加密或摘要存储；医疗附件使用私有对象存储和限时签名地址。除完成服务、依法配合或取得单独同意外，我们不向无关第三方共享个人信息。',
  ),
  _LegalSection(
    '5. 保存期限',
    '任务历史按套餐提供访问但不会因会员到期被锁定；推送、幂等、导出和客户端错误数据按公开的数据保留表清理。账号或家庭删除设 7 天冷静期，法定审计记录在必要期限内限制访问保存。',
  ),
  _LegalSection(
    '6. 你的权利',
    '你可以在应用内查询和更正宠物资料、导出照护数据、撤回通知或隐私同意、删除宠物或家庭、管理登录设备并申请注销账号。撤回非必要授权不会阻止使用不依赖该授权的功能。',
  ),
  _LegalSection(
    '7. 未成年人和变更',
    '和宠面向具备完全民事行为能力的宠物照护者。政策发生实质变化时将更新版本并再次取得必要同意；未同意新版本前不会初始化新增第三方 SDK。',
  ),
];

const _termsSections = [
  _LegalSection(
    '1. 服务说明',
    '和宠用于家庭成员记录和同步宠物日常照护任务。用户应确保加入家庭、填写资料和邀请成员的行为合法，并只向可信人员发送邀请。',
  ),
  _LegalSection(
    '2. 医疗边界',
    '和宠不提供疾病诊断、药物推荐或替代兽医的建议。用药名称、剂量和执行记录均来自用户配置；出现异常或对剂量有疑问时，应停止操作并联系执业兽医。',
  ),
  _LegalSection(
    '3. 账号与家庭责任',
    '用户应保护验证码和登录设备。家庭创建者负责成员与角色管理；管理员的撤销、纠正和额外执行会永久写入审计链。临时分享或邀请泄露时应立即撤销。',
  ),
  _LegalSection(
    '4. 付费与历史数据',
    '家庭版权益由服务端和应用商店交易凭证确认。会员到期后不会锁定已经产生的历史记录，只限制继续新增高级能力。购买、退款和恢复遵循对应应用商店规则。',
  ),
  _LegalSection(
    '5. 可用性与禁止行为',
    '用户不得绕过权限、批量攻击接口、上传违法内容或干扰其他家庭。我们会尽合理努力保障可用性，并在维护、网络或第三方平台故障时提供恢复和数据导出路径。',
  ),
  _LegalSection(
    '6. 终止与争议',
    '用户可随时退出登录、删除家庭或申请注销。正式运营主体、客服渠道、适用法律和争议解决条款必须在公开发布前由实际运营方补充并完成法律审阅。',
  ),
];
