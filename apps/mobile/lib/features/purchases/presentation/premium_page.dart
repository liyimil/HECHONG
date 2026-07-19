import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../data/purchase_repository.dart';

class PremiumPage extends ConsumerStatefulWidget {
  const PremiumPage({super.key});

  @override
  ConsumerState<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends ConsumerState<PremiumPage> {
  final store = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? subscription;
  PurchaseConfiguration? configuration;
  List<ProductDetails> products = const [];
  bool busy = true;
  String? error;
  String? status;

  @override
  void initState() {
    super.initState();
    subscription = store.purchaseStream.listen(
      handlePurchases,
      onError: (Object value) => setState(() => error = '购买状态更新失败，请稍后重试'),
    );
    load();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final familyId = await householdId();
      unawaited(
        ref
            .read(analyticsProvider)
            .record('PAYWALL_OPENED', householdId: familyId),
      );
    });
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<String> householdId() async =>
      (await ref.read(sessionProvider.future))!.householdId!;

  PurchaseRepository repository() =>
      PurchaseRepository(ref.read(apiClientProvider));

  Future<void> load() async {
    if (!Platform.isIOS) {
      setState(() => busy = false);
      return;
    }
    try {
      if (!await store.isAvailable()) {
        throw const ApiException('STORE_UNAVAILABLE', 'App Store 暂时不可用');
      }
      configuration = await repository().configuration(await householdId());
      final response = await store.queryProductDetails(
        configuration!.productIds,
      );
      if (response.error != null) {
        throw ApiException('STORE_QUERY_FAILED', response.error!.message);
      }
      products = response.productDetails;
      if (products.isEmpty) {
        error = '尚未在 App Store 配置可购买商品';
      }
    } on ApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = '家庭版加载失败，请稍后重试';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> buy(ProductDetails product) async {
    setState(() {
      busy = true;
      error = null;
      status = '正在打开 App Store…';
    });
    try {
      final param = PurchaseParam(
        productDetails: product,
        applicationUserName: configuration!.appAccountToken,
      );
      await store.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '无法发起购买，请稍后重试';
        });
      }
    }
  }

  Future<void> restore() async {
    setState(() {
      busy = true;
      status = '正在恢复购买…';
      error = null;
    });
    try {
      await store.restorePurchases(
        applicationUserName: configuration!.appAccountToken,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '恢复购买失败，请稍后重试';
        });
      }
    }
  }

  Future<void> handlePurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        if (mounted) {
          setState(() => status = '等待 App Store 确认…');
        }
        continue;
      }
      if (purchase.status == PurchaseStatus.error ||
          purchase.status == PurchaseStatus.canceled) {
        if (mounted) {
          setState(() {
            busy = false;
            status = null;
            error = purchase.status == PurchaseStatus.canceled
                ? '购买已取消'
                : purchase.error?.message ?? '购买失败';
          });
        }
        continue;
      }
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        try {
          final jws = purchase.verificationData.serverVerificationData;
          await repository().verifyApple(await householdId(), jws);
          if (purchase.pendingCompletePurchase) {
            await store.completePurchase(purchase);
          }
          unawaited(
            ref
                .read(analyticsProvider)
                .record(
                  'PURCHASE_COMPLETED',
                  householdId: await householdId(),
                  properties: const {'outcome': 'SUCCESS'},
                ),
          );
          if (mounted) {
            setState(() {
              busy = false;
              error = null;
              status = '家庭版已生效';
            });
          }
        } on ApiException catch (exception) {
          if (mounted) {
            setState(() {
              busy = false;
              error = exception.message;
              status = '交易尚未完成服务端验证';
            });
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('和宠家庭版')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.workspace_premium, size: 64),
        const SizedBox(height: 12),
        Text(
          '一个家庭，一份权益',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          '其他家庭成员免费加入。会员到期后，已经产生的历史记录仍可查看。',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        if (!Platform.isIOS)
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Android 封闭测试暂不开放支付'),
              subtitle: Text('渠道支付策略按 ADR-0001 执行；测试家庭可使用服务端白名单权益。'),
            ),
          )
        else if (busy && products.isEmpty)
          const Center(child: CircularProgressIndicator())
        else
          for (final product in products)
            Card(
              child: ListTile(
                title: Text(product.title),
                subtitle: Text(product.description),
                trailing: FilledButton(
                  onPressed: busy ? null : () => buy(product),
                  child: Text(product.price),
                ),
              ),
            ),
        if (status != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(status!, textAlign: TextAlign.center),
          ),
        if (error != null)
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(error!),
            ),
          ),
        if (Platform.isIOS)
          TextButton(
            onPressed: busy || configuration == null ? null : restore,
            child: const Text('恢复购买'),
          ),
        const SizedBox(height: 12),
        const Text(
          '购买结果必须通过和宠服务端验证后才会发放权益；客户端显示不作为最终依据。',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
