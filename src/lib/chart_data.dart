import 'dart:math' as math;
import 'ledger.dart';

typedef ChartPeriod = ({String start, String end});
typedef PlotValue = ({String day, String recordedDay, int cents});

// Clamp the day when the target month is shorter (e.g. leap day or month end).
String monthsBefore(String day, int months) {
  final end = DateTime.parse(day);
  final last = DateTime.utc(end.year, end.month - months + 1, 0);
  return dayOf(
    DateTime.utc(last.year, last.month, math.min(end.day, last.day)),
  );
}

// The axis can extend past known observations. Carry a known balance to its
// boundaries, keeping the original record date available for the readout.
List<PlotValue> pointsForPeriod(List<Total> history, ChartPeriod period) {
  Total? prior;
  final result = <PlotValue>[];
  void add(String day, Total record) =>
      result.add((day: day, recordedDay: record.day, cents: record.cents));
  for (final record in history) {
    if (record.day.compareTo(period.start) < 0) {
      prior = record;
      continue;
    }
    if (record.day.compareTo(period.end) > 0) break;
    if (result.isEmpty && record.day != period.start && prior != null)
      add(period.start, prior);
    add(record.day, record);
    prior = record;
  }
  if (prior != null) {
    if (result.isEmpty) add(period.start, prior);
    if (result.last.day != period.end) add(period.end, prior);
  }
  return result;
}

int? previousMonthEnd(List<Total> history, String day) {
  final start = '${day.substring(0, 7)}-01';
  final previous = monthsBefore(start, 1);
  return history
      .where(
        (t) => t.day.compareTo(previous) >= 0 && t.day.compareTo(start) < 0,
      )
      .lastOrNull
      ?.cents;
}

typedef SourceAnalysis = ({
  String name,
  int cents,
  List<MapEntry<String, int>> kinds,
  List<Total> history,
  Map<String, List<Total>> kindHistory,
});
List<SourceAnalysis> sourceAnalyses(Ledger ledger, String day) {
  final draft = ledger.draftFor(day);
  final byId = {for (final a in ledger.assets) a.id: a};
  final records = <String, List<Entry>>{};
  for (final entry in ledger.entries) {
    final name = byId[entry.assetId]!.source;
    if (draft.containsKey(name) && entry.day.compareTo(day) <= 0)
      records.putIfAbsent(name, () => []).add(entry);
  }
  final result = <SourceAnalysis>[];
  for (final group in draft.entries) {
    final kinds = <String, int>{};
    var total = 0;
    for (final item in group.value) {
      kinds[item.kind] = (kinds[item.kind] ?? 0) + item.cents;
      total += item.cents;
    }
    final sorted = kinds.entries.toList()
      ..sort((a, b) {
        final order = b.value.compareTo(a.value);
        return order == 0 ? a.key.compareTo(b.key) : order;
      });
    final byKind = <String, List<Entry>>{};
    for (final e in records[group.key] ?? <Entry>[]) {
      byKind.putIfAbsent(byId[e.assetId]!.kind, () => []).add(e);
    }
    result.add((
      name: group.key,
      kindHistory: {
        for (final g in byKind.entries) g.key: dailyTotals(g.value),
      },
      cents: total,
      kinds: sorted,
      history: dailyTotals(records[group.key] ?? []),
    ));
  }
  return result..sort((a, b) {
    final order = b.cents.compareTo(a.cents);
    return order == 0 ? a.name.compareTo(b.name) : order;
  });
}
