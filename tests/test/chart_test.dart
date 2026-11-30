import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_pot/chart_data.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/statistics.dart';
import 'package:money_pot/trend_chart.dart';
import 'package:money_pot/trend_range.dart';

void main() {
  const a = '2024-01-01', b = '2024-06-01', c = '2025-01-01';
  const history = <Total>[
    (day: a, cents: 10000),
    (day: b, cents: 15000),
    (day: c, cents: 11000),
  ];

  test('calendar presets clamp month ends and leap days', () {
    expect(monthsBefore('2024-02-29', 12), '2023-02-28');
    expect(monthsBefore('2024-08-31', 6), '2024-02-29');
  });
  test(
    'inclusive axis retains opening balances and never invents prehistory',
    () {
      List<PlotValue> window(String start, String end) =>
          pointsForPeriod(history, (start: start, end: end));
      expect(window(a, a), [(day: a, recordedDay: a, cents: 10000)]);
      expect(window('2023-01-01', '2023-12-31'), isEmpty);
      expect(window('2023-12-01', a).single.day, a);
      expect(window('2024-05-01', '2024-06-02'), [
        (day: '2024-05-01', recordedDay: a, cents: 10000),
        (day: b, recordedDay: b, cents: 15000),
        (day: '2024-06-02', recordedDay: b, cents: 15000),
      ]);
      expect(window('2025-05-01', '2025-06-01').map((p) => p.recordedDay), [
        c,
        c,
      ]);
    },
  );
  test(
    'irregular smooth segments pass through observations without overshoot',
    () {
      const points = [
        Offset(0, 80),
        Offset(2, 15),
        Offset(40, 15),
        Offset(55, 83),
        Offset(80, 42),
      ];
      final metric = smoothTrendPath(points).computeMetrics().single;
      final visited = <int>{};
      for (var t = 0.0; t < metric.length; t += 0.1) {
        final p = metric.getTangentForOffset(t)!.position;
        var i = 1;
        while (i < points.length - 1 && p.dx > points[i].dx) {
          i++;
        }
        final ends = [points[i - 1].dy, points[i].dy]..sort();
        expect(p.dy, inInclusiveRange(ends.first - .2, ends.last + .2));
        if ((p - points[i]).distance < .25) visited.add(i);
      }
      expect(visited, containsAll([1, 2, 3, 4]));
    },
  );
  test(
    'source totals aggregate products by kind and retain closed item history',
    () {
      final initial = const Ledger.empty()
          .addAsset('银行', '定期', '一年', a, 10000)
          .addAsset('银行', '定期', '两年', a, 20000)
          .addAsset('钱包', '余额', '', b, 5000);
      final updated = initial.record(b, {'a1': 11000}).archive('a2', c);
      final draft = updated.draftFor(c)..['空来源'] = [];
      final book = updated.commitDraft(c, draft);
      final early = sourceAnalyses(book, b).first;
      expect(early.kinds.single.value, 31000);
      final sources = sourceAnalyses(book, c);
      expect(sources.map((s) => s.name), ['银行', '钱包', '空来源']);
      expect(sources.first.history, [
        (day: a, cents: 30000),
        (day: b, cents: 31000),
        (day: c, cents: 11000),
      ]);
      expect(sources.first.kinds.single.value, 11000);
      expect(sources.last.history, isEmpty);
      expect(sources.fold(0, (n, s) => n + s.cents), book.trend(c).last.cents);
    },
  );
  testWidgets('custom range validation, cancel and same-day selection', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OverviewTrend(history: history, day: c),
        ),
      ),
    );
    TrendChart chart() => t.widget<TrendChart>(find.byType(TrendChart));
    Future<void> click(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    expect(chart().period, (start: a, end: c));
    await click('近6个月');
    expect(chart().period, (start: '2024-07-01', end: c));
    await click('自定义');
    await click('取消');
    expect(chart().period.start, '2024-07-01');
    await click('自定义');
    await t.enterText(find.byKey(const ValueKey('range-start')), b);
    await t.enterText(find.byKey(const ValueKey('range-end')), a);
    await click('应用');
    expect(find.textContaining('结束日期须'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('range-end')), '2025-02-30');
    await click('应用');
    expect(find.textContaining('有效日期'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('range-end')), b);
    await click('应用');
    expect(chart().period, (start: b, end: b));
    expect(find.text('2024-06-01　¥150.00'), findsOneWidget);
    await click('全部');
    expect(chart().period, (start: a, end: c));
  });
  testWidgets(
    'statistics sections stay vertically ordered at desktop and narrow widths',
    (t) async {
      final ledger = const Ledger.empty()
          .addAsset('银行', '活期', '', a, 10000)
          .addAsset('钱包', '余额', '', a, 0)
          .record(b, {'a1': 9000, 'a2': 0})
          .addAsset('新来源', '余额', '', c, 500);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      for (final w in [1024.0, 340.0]) {
        t.view.physicalSize = Size(w, 900);
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatisticsPage(ledger: ledger, day: c),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final positions = [
          for (final title in ['资产构成', '来源明细', '银行', '钱包'])
            t.getTopLeft(find.text(title).last).dy,
        ];
        expect(positions, orderedEquals([...positions]..sort()));
        expect(find.text('种类占比'), findsNothing);
        final link = find.byKey(const ValueKey('source-detail-银行'));
        expect(find.text('较上次 −¥10.00'), findsOneWidget);
        expect(find.text('较上次持平'), findsOneWidget);
        expect(find.text('首次记录'), findsOneWidget);
        final arrow = find.descendant(
          of: link,
          matching: find.byIcon(Icons.chevron_right),
        );
        expect(t.getRect(link).right - t.getRect(arrow).right, closeTo(6, .1));
        await t.ensureVisible(link);
        await t.tap(link);
        await t.pumpAndSettle();
        expect(find.text('种类占比'), findsOneWidget);
        expect(find.text('活期走势'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    },
  );
}
