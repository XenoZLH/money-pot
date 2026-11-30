import 'dart:convert';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_pot/chart_data.dart';
import 'package:money_pot/dashboard.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/ledger_exchange.dart';
import 'package:money_pot/ledger_store.dart';
import 'package:money_pot/statistics.dart';
import 'package:money_pot/trend_chart.dart';

void main() {
  const day = '2026-11-26';
  final demo = Ledger.fromJson(
    jsonDecode(File('fixtures/savings-demo.json').readAsStringSync()),
  );

  testWidgets('zero kinds toggle without changing the shared date axis', (
    t,
  ) async {
    final book = demo.addAsset('支付宝', '空仓', '', '2026-11-01', 0);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatisticsPage(ledger: book, day: day),
          ),
        ),
      ),
    );
    final link = find.byKey(const ValueKey('source-detail-支付宝'));
    await t.ensureVisible(link);
    await t.tap(link);
    await t.pumpAndSettle();
    expect(find.text('理财走势'), findsNothing);
    expect(find.text('空仓走势'), findsNothing);
    expect(find.text('余额宝走势'), findsOneWidget);
    final toggle = find.byType(SwitchListTile);
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(find.text('理财走势'), findsOneWidget);
    expect(find.text('空仓走势'), findsOneWidget);
    final charts = t.widgetList<TrendChart>(find.byType(TrendChart));
    expect(charts.map((chart) => chart.period).toSet(), {
      (start: '2026-02-13', end: day),
    });
    expect(
      charts.singleWhere((c) => c.title == '余额宝走势').values.first.day,
      '2026-10-22',
    );
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(find.text('空仓走势'), findsNothing);
  });

  test(
    'fixture exercises late sources, closed kinds and the last point of the prior month',
    () {
      final history = demo.trend(day);
      expect(history, hasLength(9));
      expect(history.last.cents, 4450000);
      expect(previousMonthEnd(history, day), 4250000);
      expect(previousMonthEnd(history, '2026-05-31'), isNull);
      expect(previousMonthEnd(history, '2026-01-01'), 1800000);
      expect(sourceAnalyses(demo, '2025-12-31'), hasLength(1));
      final source = sourceAnalyses(
        demo,
        day,
      ).singleWhere((s) => s.name == '支付宝');
      expect(source.kinds.map((k) => k.key), ['余额宝', '余额']);
      expect(source.kindHistory['理财']!.last, (day: '2026-10-22', cents: 0));
      expect(source.kindHistory['余额宝']!.first.day, '2026-10-22');
    },
  );
  test(
    'transfer within a draft cannot earn a goal on an intermediate balance',
    () {
      const start = '2026-05-01', end = '2026-05-03';
      final book = const Ledger.empty()
          .addAsset('银行', '活期', '', start, 10000)
          .addAsset('钱包', '余额', '', start, 9000)
          .startGoal(20000, start);
      final draft = book.draftFor(end);
      DraftItem withAmount(DraftItem old, int amount) =>
          (id: old.id, kind: old.kind, product: old.product, cents: amount);
      draft['银行'] = [withAmount(draft['银行']!.single, 15000)];
      draft['钱包'] = [withAmount(draft['钱包']!.single, 4000)];
      final transferred = book.commitDraft(end, draft);
      expect(transferred.goals.single.achieved, isNull);
      expect(() => transferred.startGoal(25000, end), throwsFormatException);
      final reached = transferred
          .record(end, {'a1': 16000})
          .archive('a2', '2026-05-04');
      expect(reached.goals.single.achieved, end);
      final next = reached.startGoal(30000, '2026-05-05');
      expect(next.goals.last.achieved, isNull);
      expect(savingDays(next.goals.last.start, '2026-05-05'), 0);
      expect(savingDays(start, end), 2);
      expect(() => reached.startGoal(25000, start), throwsFormatException);
      expect(book.toJson()['version'], 3);
      expect(
        () => Ledger.fromJson({
          ...book.toJson(),
          'goals': [
            {'targetCents': -1, 'start': start, 'achieved': null},
          ],
        }),
        throwsFormatException,
      );
    },
  );
  test(
    'target can be earned from the opening balance or a backdated record',
    () {
      final base = const Ledger.empty().addAsset(
        '银行',
        '活期',
        '',
        '2024-02-28',
        15000,
      );
      expect(
        base.startGoal(14000, '2024-03-01').goals.single.achieved,
        '2024-03-01',
      );
      final booked = base.startGoal(18000, '2024-02-28').record('2024-03-02', {
        'a1': 16000,
      });
      final backdated = booked.record('2024-02-29', {'a1': 18000});
      expect(backdated.goals.single.achieved, '2024-02-29');
      expect(savingDays('2024-02-28', '2024-03-01'), 2);
    },
  );
  test(
    'complete backup restores goals, dates, totals and audit history after reopening',
    () async {
      final dir = await Directory.systemTemp.createTemp('money-pot-goals-');
      addTearDown(() => dir.delete(recursive: true));
      final source = LedgerStore(Directory.fromUri(dir.uri.resolve('source/')));
      final dest = LedgerStore(Directory.fromUri(dir.uri.resolve('restored/')));
      final backup = File.fromUri(dir.uri.resolve('export.json'));
      await source.save(const Ledger.empty(), demo);
      await exportLedger(source, backup, ExportFormat.json);
      await dest.save(const Ledger.empty(), await readBackup(backup));
      final reopened = await LedgerStore(dest.directory).load();
      expect(reopened.toJson(), demo.toJson());
      expect(reopened.goals.first.achieved, '2026-07-16');
      expect(reopened.goals.last.target, 5000000);
      expect(reopened.trend(day).last.cents, 4450000);
    },
  );
  testWidgets('growth ranges have independent start/end balances', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Dashboard(
              history: demo.trend(day),
              day: day,
              onDay: (_) {},
              onHistory: () {},
              savings: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    Future<void> choose(String label) async {
      await t.tap(find.byKey(const ValueKey('growth-range')));
      await t.pumpAndSettle();
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    expect(find.text('+237.1%'), findsOneWidget);
    await choose('本年累计');
    expect(find.text('+147.2%'), findsOneWidget);
    await choose('近6个月累计');
    expect(find.text('+80.9%'), findsOneWidget);
    await choose('自定义时间');
    await t.enterText(find.byKey(const ValueKey('range-start')), '2026-10-08');
    await t.enterText(find.byKey(const ValueKey('range-end')), '2026-10-22');
    await t.tap(find.text('应用'));
    await t.pumpAndSettle();
    expect(find.text('+0.2%'), findsOneWidget);
    expect(find.text('+¥2,000.00'), findsOneWidget);
  });
  testWidgets('hovering a donut segment reveals and clears the source amount', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatisticsPage(ledger: demo, day: day),
          ),
        ),
      ),
    );
    final center = t.getCenter(find.text('总资产')).translate(0, 11);
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(center.translate(75, 0));
    await t.pump();
    expect(find.text('中国银行'), findsNWidgets(3));
    await mouse.moveTo(Offset.zero);
    await t.pump();
    expect(find.text('总资产'), findsOneWidget);
    await mouse.removePointer();
  });
}
