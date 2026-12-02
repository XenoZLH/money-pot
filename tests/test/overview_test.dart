import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/balance.dart';
import 'package:money_pot/overview.dart';
import 'package:money_pot/palette.dart';
import 'package:money_pot/savings_panel.dart';
import 'package:money_pot/trend_range.dart';

void main() {
  final fixture = const Ledger.empty().addAsset(
    '银行',
    '活期',
    '',
    '2024-01-01',
    10000,
  );
  test('amount entry keeps exact cents', () {
    expect(parseBalance('3.12'), 312);
    expect(parseBalance('3.123'), isNull);
    expect(parseBalance('-5'), isNull);
  });
  testWidgets(
    'back at either level discards that draft, final save commits once',
    (t) async {
      var saved = fixture, calls = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Overview(
            initial: fixture,
            save: (_, next) async {
              saved = next;
              calls++;
            },
          ),
        ),
      );
      Future<void> click(String s) async {
        await t.tap(find.text(s).last);
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        await t.pageBack();
        await t.pumpAndSettle();
      }

      await click('新增记录');
      expect(find.text('活期'), findsNothing);
      await click('银行');
      final balance = find.byKey(const ValueKey('balance-0'));
      await t.enterText(balance, '123.45');
      await back();
      expect(find.text('¥100.00'), findsOneWidget);
      await click('银行');
      await t.enterText(balance, '123.45');
      await click('保存');
      expect(find.text('¥123.45'), findsOneWidget);
      expect(calls, 0);
      await back();
      expect(calls, 0);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('book-total'))).data,
        '¥100.00',
      );
      await click('新增记录');
      await click('银行');
      await t.enterText(balance, '123.456');
      await click('保存');
      expect(find.textContaining('最多两位小数'), findsOneWidget);
      await t.enterText(balance, '123.45');
      await click('保存');
      await click('保存');
      expect(calls, 1);
      expect(
        saved.updates.single.changes.single,
        contains('¥100.00 → ¥123.45'),
      );
    },
  );
  testWidgets('pencil actions stage a source and asset rename before saving', (
    t,
  ) async {
    var saved = fixture, calls = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Overview(
          initial: fixture,
          save: (_, next) async {
            saved = next;
            calls++;
          },
        ),
      ),
    );
    Future<void> click(Finder target) async {
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await click(find.text('新增记录'));
    await click(find.byTooltip('来源改名'));
    await t.enterText(find.byKey(const ValueKey('source-name')), '工资银行');
    await click(find.text('确定'));
    await click(find.text('工资银行'));
    await click(find.byTooltip('资产改名'));
    await t.enterText(find.byKey(const ValueKey('kind-0')), '储蓄');
    await t.enterText(find.byKey(const ValueKey('product-0')), '工资卡');
    await click(find.text('保存'));
    expect(calls, 0);
    await click(find.text('保存'));
    expect(calls, 1);
    expect(saved.entries, fixture.entries);
    expect(assetLabel(saved.assets.single), '工资银行 · 储蓄 · 工资卡');
    expect(saved.updates.single.changes, hasLength(2));
  });
  testWidgets(
    'removing a source and removing a kind are staged independently',
    (t) async {
      var saved = fixture;
      await t.pumpWidget(
        MaterialApp(
          home: Overview(
            initial: fixture,
            save: (_, next) async {
              saved = next;
            },
          ),
        ),
      );
      Future<void> click(String s) async {
        await t.tap(find.text(s).last);
        await t.pumpAndSettle();
      }

      await click('新增记录');
      await click('银行');
      await t.tap(find.byTooltip('删除种类'));
      await t.pumpAndSettle();
      await click('保存');
      await click('保存');
      expect(saved.draftFor(dayOf(DateTime.now()))['银行'], isEmpty);
      await click('新增记录');
      await t.tap(find.byTooltip('删除来源'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(saved.draftFor(dayOf(DateTime.now())).containsKey('银行'), isTrue);
      await click('新增记录');
      await t.tap(find.byTooltip('删除来源'));
      await t.pumpAndSettle();
      await click('保存');
      expect(saved.draftFor(dayOf(DateTime.now())).containsKey('银行'), isFalse);
      expect(saved.snapshot('2024-01-01')['a1']!.cents, 10000);
    },
  );
  testWidgets('error preserves the complete draft for retry', (t) async {
    var attempts = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Overview(
          initial: fixture,
          save: (_, _) async {
            if (++attempts == 1) throw const FormatException('保存冲突');
          },
        ),
      ),
    );
    Future<void> click(String s) async {
      await t.tap(find.text(s).last);
      await t.pumpAndSettle();
    }

    await click('新增记录');
    await click('银行');
    await t.enterText(find.byKey(const ValueKey('balance-0')), '150.70');
    await click('保存');
    await click('保存');
    expect(find.text('保存冲突'), findsOneWidget);
    expect(find.text('¥150.70'), findsOneWidget);
    await click('保存');
    expect(
      t.widget<Text>(find.byKey(const ValueKey('book-total'))).data,
      '¥150.70',
    );
  });
  testWidgets(
    'compact and desktop navigation, percentages and month baseline',
    (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final now = DateTime.now(),
          prior = dayOf(DateTime(now.year, now.month, 0));
      final base = const Ledger.empty().addAsset('银行', '活期', '', prior, 10000);
      final book = base.record(dayOf(now), {'a1': 12500});
      await t.pumpWidget(
        MaterialApp(
          home: Overview(initial: book, save: (_, _) async {}),
        ),
      );
      for (final w in [1280.0, 1024.0, 600.0, 390.0]) {
        t.view.physicalSize = Size(w, 800);
        await t.pumpAndSettle();
        expect(find.text('+¥25.00'), findsOneWidget);
        expect(find.text('+25.0%'), findsOneWidget);
        final savings = t.getRect(find.byType(SavingsPanel));
        final trend = t.getRect(find.byType(OverviewTrend));
        final recent = t.getRect(find.widgetWithText(BookPanel, '最近记录'));
        expect(trend.left, savings.left);
        expect(trend.right, savings.right);
        expect(recent.left, trend.left);
        expect(recent.right, trend.right);
        expect(trend.top, greaterThan(savings.bottom));
        expect(recent.top, greaterThan(trend.bottom));
        expect(t.takeException(), isNull);
      }
      await t.tap(find.text('统计分析'));
      await t.pumpAndSettle();
      expect(find.text('资产构成'), findsOneWidget);
      expect(find.text('100.0%'), findsOneWidget);
      expect(find.text('活期'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
