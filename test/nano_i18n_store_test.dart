import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';

void main() {
  group('Store & Auth i18n tests', () {
    test('Slang translations for store switch properly between zh_CN and en', () async {
      await LocaleSettings.setLocale(AppLocale.zhCn);
      expect(t.store.pageTitle, '商城');
      expect(t.store.card.devicesCount(n: 5), '5台');
      expect(t.store.card.checkoutBtn(amount: '¥200'), '去结算 ¥200');
      expect(t.store.billingPeriods.year, '年付');
      expect(t.store.billingPeriods.month, '月付');
      expect(t.store.orderConfirm.pageTitle, '确认订单');
      expect(t.store.cashier.title, '收银台');

      await LocaleSettings.setLocale(AppLocale.en);
      expect(t.store.pageTitle, 'Store');
      expect(t.store.card.devicesCount(n: 5), '5 Devices');
      expect(t.store.card.checkoutBtn(amount: '¥200'), 'Checkout ¥200');
      expect(t.store.billingPeriods.year, 'Annual');
      expect(t.store.billingPeriods.month, 'Monthly');
      expect(t.store.orderConfirm.pageTitle, 'Confirm Order');
      expect(t.store.cashier.title, 'Cashier');
    });

    test('NanoPlanMeta cache invalidates on locale switch', () async {
      final testPlan = Plan(
        id: 999,
        groupId: 1,
        transferEnable: 200,
        name: '金牛座 - 极速稳健',
        show: 1,
        sort: 1,
        renew: 1,
        content: '5台设备 不限速',
        monthPrice: 2500,
        yearPrice: 24000,
        resetTrafficMethod: 0,
        capacityLimit: 10,
        createdAt: 1700000000,
        updatedAt: 1700000000,
      );

      // Chinese locale
      await LocaleSettings.setLocale(AppLocale.zhCn);
      final metaZh = NanoPlanMeta.fromPlan(testPlan);
      expect(metaZh.discountChipLabel, '8折');
      expect(metaZh.tagline, '平稳大容量 · 坚如磐石');
      expect(metaZh.speedText, '不限速');

      // English locale
      await LocaleSettings.setLocale(AppLocale.en);
      final metaEn = NanoPlanMeta.fromPlan(testPlan);
      expect(metaEn.discountChipLabel, '20% OFF');
      expect(metaEn.tagline, 'Stable High Capacity · Rock Solid');
      expect(metaEn.speedText, 'Unlimited');
    });
  });
}
