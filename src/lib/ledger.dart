import 'balance.dart';
part 'record_draft.dart';
part 'savings.dart';

typedef SourceMark = ({String name, String day, bool active});
typedef BookUpdate = ({String day, DateTime? savedAt, List<String> changes});

typedef Asset = ({
  String id,
  String source,
  String kind,
  String product,
  String? archivedOn,
});
typedef Entry = ({String assetId, String day, int cents});
typedef Total = ({String day, int cents});

String dayOf(DateTime date) => date.toIso8601String().substring(0, 10);

bool validDay(String value) {
  final date = DateTime.tryParse(value);
  return value.length == 10 && date != null && dayOf(date) == value;
}

String assetLabel(Asset a) =>
    [a.source, a.kind, if (a.product.isNotEmpty) a.product].join(' · ');

class Ledger {
  const Ledger.empty()
    : assets = const [],
      entries = const [],
      sources = const [],
      updates = const [],
      goals = const [];
  Ledger._(
    Iterable<Asset> assets,
    Iterable<Entry> entries, [
    this.sources = const [],
    this.updates = const [],
    this.goals = const [],
  ]) : assets = List.unmodifiable(assets),
       entries = List.unmodifiable(entries);

  final List<Asset> assets;
  final List<Entry> entries;
  final List<SourceMark> sources;
  final List<BookUpdate> updates;
  final List<SavingsGoal> goals;

  Map<String, Entry> snapshot(String day) {
    final result = <String, Entry>{};
    for (final entry in entries) {
      final previous = result[entry.assetId];
      if (entry.day.compareTo(day) <= 0 &&
          (previous == null || previous.day.compareTo(entry.day) < 0)) {
        result[entry.assetId] = entry;
      }
    }
    return result;
  }

  List<Total> trend(String through) =>
      dailyTotals(entries.where((e) => e.day.compareTo(through) <= 0));

  Ledger addAsset(
    String source,
    String kind,
    String product,
    String day,
    int cents,
  ) {
    source = source.trim();
    kind = kind.trim();
    product = product.trim();
    if (source.isEmpty || kind.isEmpty) throw const FormatException('请填写来源和种类');
    if (assets.any(
      (a) =>
          a.archivedOn == null &&
          a.source == source &&
          a.kind == kind &&
          a.product == product,
    )) {
      throw const FormatException('同名资产已存在，可以更新余额或填写不同的产品名');
    }
    return _appendAsset(source, kind, product, day, cents)._settleGoal();
  }

  Ledger _appendAsset(
    String source,
    String kind,
    String product,
    String day,
    int cents,
  ) {
    var number = assets.length + 1;
    while (assets.any((a) => a.id == 'a$number')) {
      number++;
    }
    final asset = (
      id: 'a$number',
      source: source,
      kind: kind,
      product: product,
      archivedOn: null,
    );
    return Ledger._(
      [...assets, asset],
      entries,
      sources,
      updates,
      goals,
    )._record(day, {asset.id: cents});
  }

  Ledger record(String day, Map<String, int> amounts) =>
      _record(day, amounts)._settleGoal();

  Ledger _record(String day, Map<String, int> amounts) {
    if (!validDay(day)) throw const FormatException('日期无效');
    final byId = {for (final a in assets) a.id: a};
    for (final item in amounts.entries) {
      final asset = byId[item.key];
      if (asset == null ||
          (asset.archivedOn != null && day.compareTo(asset.archivedOn!) >= 0)) {
        throw const FormatException('无法在所选日期更新已归档的资产');
      }
      _checkAmount(item.value);
    }
    return Ledger._(
      assets,
      [
        for (final e in entries)
          if (e.day != day || !amounts.containsKey(e.assetId)) e,
        for (final e in amounts.entries)
          (assetId: e.key, day: day, cents: e.value),
      ],
      sources,
      updates,
      goals,
    );
  }

  Ledger archive(String id, String day) => _archive(id, day)._settleGoal();

  Ledger _archive(String id, String day) {
    if (entries.any((e) => e.assetId == id && e.day.compareTo(day) > 0)) {
      throw const FormatException('该资产还有更晚的记录，请选择最后记录日或之后的日期归档');
    }
    final cleared = _record(day, {id: 0});
    return Ledger._(
      [
        for (final a in assets)
          if (a.id == id)
            (
              id: a.id,
              source: a.source,
              kind: a.kind,
              product: a.product,
              archivedOn: day,
            )
          else
            a,
      ],
      cleared.entries,
      sources,
      updates,
      goals,
    );
  }

  Map<String, Object> toJson() => {
    'version': goals.isEmpty ? 2 : 3,
    if (goals.isNotEmpty)
      'goals': [
        for (final g in goals)
          {'targetCents': g.target, 'start': g.start, 'achieved': g.achieved},
      ],
    'sources': [
      for (final s in sources)
        {'name': s.name, 'date': s.day, 'active': s.active},
    ],
    'updates': [
      for (final u in updates)
        {
          'date': u.day,
          'savedAt': u.savedAt?.toUtc().toIso8601String(),
          'changes': u.changes,
        },
    ],
    'assets': [
      for (final a in assets)
        {
          'id': a.id,
          'source': a.source,
          'kind': a.kind,
          'product': a.product,
          'archivedOn': a.archivedOn,
        },
    ],
    'balances': [
      for (final e in entries)
        {'assetId': e.assetId, 'date': e.day, 'cents': e.cents},
    ],
  };

  factory Ledger.fromJson(Object? data) {
    if (data is! Map ||
        data['version'] is! int ||
        ![1, 2, 3].contains(data['version']) ||
        data['assets'] is! List ||
        data['balances'] is! List) {
      throw const FormatException('账本格式或版本无法识别');
    }
    final assets = <String, Asset>{};
    for (final item in data['assets'] as List) {
      if (item case {
        'id': String id,
        'source': String source,
        'kind': String kind,
        'product': String product,
        'archivedOn': String? archived,
      }) {
        if (id.isEmpty ||
            source.trim().isEmpty ||
            kind.trim().isEmpty ||
            assets.containsKey(id) ||
            (archived != null && !validDay(archived))) {
          throw const FormatException('资产项目无效');
        }
        assets[id] = (
          id: id,
          source: source,
          kind: kind,
          product: product,
          archivedOn: archived,
        );
      } else {
        throw const FormatException('资产字段无效');
      }
    }
    final records = <(String, String), Entry>{};
    for (final item in data['balances'] as List) {
      if (item case {
        'assetId': String id,
        'date': String day,
        'cents': int cents,
      }) {
        final asset = assets[id];
        if (asset == null ||
            !validDay(day) ||
            records.containsKey((id, day)) ||
            (asset.archivedOn != null &&
                day.compareTo(asset.archivedOn!) > 0)) {
          throw const FormatException('余额记录无效');
        }
        _checkAmount(cents);
        records[(id, day)] = (assetId: id, day: day, cents: cents);
      } else {
        throw const FormatException('余额字段无效');
      }
    }
    for (final a in assets.values) {
      if (a.archivedOn != null && records[(a.id, a.archivedOn!)]?.cents != 0) {
        throw const FormatException('归档日期缺少清零记录');
      }
    }
    final sources = <SourceMark>[];
    final updates = <BookUpdate>[];
    if (data['version'] == 1) {
      final byDay = <String, List<String>>{};
      for (final r in records.values) {
        byDay
            .putIfAbsent(r.day, () => [])
            .add('${assetLabel(assets[r.assetId]!)}　${money(r.cents)}');
      }
      final days = byDay.keys.toList()..sort();
      for (final day in days) {
        updates.add((day: day, savedAt: null, changes: byDay[day]!));
      }
    } else {
      if (data['sources'] is! List || data['updates'] is! List)
        throw const FormatException('来源或更新日志缺失');
      final sourceDays = <(String, String)>{};
      for (final s in data['sources'] as List) {
        if (s
            case {
              'name': String name,
              'date': String day,
              'active': bool active,
            }
            when name.trim().isNotEmpty &&
                validDay(day) &&
                sourceDays.add((name, day))) {
          sources.add((name: name, day: day, active: active));
        } else {
          throw const FormatException('来源记录无效');
        }
      }
      for (final u in data['updates'] as List) {
        if (u
            case {
              'date': String day,
              'savedAt': String? stamp,
              'changes': List changes,
            }
            when validDay(day) &&
                changes.isNotEmpty &&
                changes.every((c) => c is String)) {
          final time = stamp == null ? null : DateTime.tryParse(stamp);
          if (stamp != null && time == null)
            throw const FormatException('保存时间无效');
          updates.add((
            day: day,
            savedAt: time,
            changes: List<String>.unmodifiable(changes),
          ));
        } else {
          throw const FormatException('更新记录无效');
        }
      }
    }
    return Ledger._(
      assets.values,
      records.values,
      List.unmodifiable(sources),
      List.unmodifiable(updates),
      data['version'] == 3 ? _readGoals(data['goals']) : const [],
    );
  }

  static void _checkAmount(int cents) {
    if (cents < 0 || cents > 99999999999999)
      throw const FormatException('余额超出可录入范围');
  }
}

List<Total> dailyTotals(Iterable<Entry> entries) {
  final ordered = entries.toList()..sort((a, b) => a.day.compareTo(b.day));
  final balances = <String, int>{};
  final totals = <String, int>{};
  var total = 0;
  for (final e in ordered) {
    total += e.cents - (balances[e.assetId] ?? 0);
    balances[e.assetId] = e.cents;
    totals[e.day] = total;
  }
  return [for (final t in totals.entries) (day: t.key, cents: t.value)];
}
