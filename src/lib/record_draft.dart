part of 'ledger.dart';

typedef DraftItem = ({String? id, String kind, String product, int cents});
typedef SourceDraft = Map<String, List<DraftItem>>;

extension RecordEditing on Ledger {
  Set<String> get sourceNames => {
    for (final asset in assets) asset.source,
    for (final mark in sources) mark.name,
  };

  SourceDraft draftFor(String day) {
    final snapshot = this.snapshot(day);
    final result = <String, List<DraftItem>>{};
    final latest = <String, SourceMark>{};
    for (final mark in sources) {
      if (mark.day.compareTo(day) <= 0 &&
          (latest[mark.name]?.day ?? '').compareTo(mark.day) <= 0)
        latest[mark.name] = mark;
    }
    for (final mark in latest.values) {
      if (mark.active) result[mark.name] = [];
    }
    for (final a in assets) {
      final entry = snapshot[a.id];
      if (entry != null &&
          (a.archivedOn == null || a.archivedOn!.compareTo(day) > 0)) {
        result.putIfAbsent(a.source, () => []).add((
          id: a.id,
          kind: a.kind,
          product: a.product,
          cents: entry.cents,
        ));
      }
    }
    return result;
  }

  Ledger commitDraft(
    String day,
    SourceDraft draft, {
    DateTime? savedAt,
    Set<String> confirmedSources = const {},
    Map<String, String> sourceRenames = const {},
  }) {
    if (!validDay(day)) throw const FormatException('日期无效');
    final current = draftFor(day);
    final previous = snapshot(day);
    var next = this;
    final marks = [...sources];
    final changes = <String>[];
    final renamedAssets = <String, DraftItem>{};
    final renamedSources = Map.of(sourceRenames)
      ..removeWhere((name, target) => name == target);
    if (renamedSources.isNotEmpty) {
      final usedNames = {...sourceNames, ...draft.keys};
      for (final rename in renamedSources.entries) {
        if (!current.containsKey(rename.key) ||
            !draft.containsKey(rename.key)) {
          throw const FormatException('只能为保留的来源改名');
        }
        if (rename.value.trim().isEmpty || !usedNames.add(rename.value)) {
          throw const FormatException('来源名称不能为空，也不能与已有来源重名');
        }
      }
    }
    void mark(String name, bool active) {
      marks.removeWhere((s) => s.name == name && s.day == day);
      marks.add((name: name, day: day, active: active));
    }

    for (final name in {...current.keys, ...draft.keys}) {
      if (name.trim().isEmpty) throw const FormatException('来源名称不能为空');
      final displayName = renamedSources[name] ?? name;
      if (displayName != name) changes.add('来源改名 · $name → $displayName');
      final old = current[name] ?? [];
      final items = draft[name] ?? [];
      final removedSource = !draft.containsKey(name);
      if (removedSource) {
        final ids = assets
            .where((a) => a.source == name)
            .map((a) => a.id)
            .toSet();
        if (entries.any(
              (e) => ids.contains(e.assetId) && e.day.compareTo(day) > 0,
            ) ||
            sources.any((s) => s.name == name && s.day.compareTo(day) > 0)) {
          throw FormatException('“$name”有更晚的记录，请在最后记录日或之后删除来源');
        }
        changes.add('删除来源 · $name');
        mark(name, false);
      } else if (!current.containsKey(name)) {
        changes.add('新增来源 · $name');
        mark(name, true);
      } else if (items.isEmpty && old.isNotEmpty) {
        mark(
          name,
          true,
        ); // Keep the source visible after its last kind is removed.
      }
      final ids = items.map((i) => i.id).whereType<String>().toSet();
      for (final item in old.where((i) => !ids.contains(i.id))) {
        next = next._archive(item.id!, day);
        changes.add(
          '删除种类 · ${_itemLabel(displayName, item)}　${money(item.cents)} → ${money(0)}',
        );
      }
      final seen = <(String, String)>{};
      final before = {for (final i in old) i.id: i};
      final renamedInSource = <String, DraftItem>{};
      for (final item in items) {
        final prior = before[item.id];
        if (prior != null &&
            (prior.kind != item.kind || prior.product != item.product)) {
          renamedInSource[item.id!] = item;
        }
      }
      renamedAssets.addAll(renamedInSource);
      final closures =
          sources
              .where(
                (s) => s.name == name && !s.active && s.day.compareTo(day) > 0,
              )
              .map((s) => s.day)
              .toList()
            ..sort();
      final closeDay = closures.firstOrNull;
      for (final item in items) {
        if (item.kind.trim().isEmpty || !seen.add((item.kind, item.product)))
          throw const FormatException('种类名称不能为空，同类产品请填写不同的产品名');
        final label = _itemLabel(displayName, item);
        if (item.id == null) {
          // A backdated first observation can belong to an already-known later asset.
          final future = next.assets
              .where(
                (a) =>
                    a.source == name &&
                    a.kind == item.kind &&
                    a.product == item.product &&
                    (closeDay == null ||
                        (a.archivedOn != null &&
                            a.archivedOn!.compareTo(closeDay) <= 0)) &&
                    (a.archivedOn == null ||
                        a.archivedOn!.compareTo(day) > 0) &&
                    !next.entries.any(
                      (e) => e.assetId == a.id && e.day.compareTo(day) <= 0,
                    ),
              )
              .firstOrNull;
          if (future == null) {
            next = next._appendAsset(
              name,
              item.kind,
              item.product,
              day,
              item.cents,
            );
            // Respect a source deletion already recorded after this backdated addition.
            if (closeDay != null)
              next = next._archive(next.assets.last.id, closeDay);
          } else {
            next = next._record(day, {future.id: item.cents});
          }
          changes.add('新增记录 · $label　${money(item.cents)}');
        } else {
          final prior = before.remove(item.id);
          if (prior == null) throw const FormatException('资产不属于当前来源');
          if (renamedInSource.containsKey(item.id)) {
            changes.add('资产改名 · ${_itemLabel(displayName, prior)} → $label');
          }
          if (prior.cents != item.cents) {
            next = next._record(day, {item.id!: item.cents});
            changes.add(
              '修改余额 · $label　${money(prior.cents)} → ${money(item.cents)}',
            );
          } else if (confirmedSources.contains(name) &&
              renamedInSource.isEmpty &&
              displayName == name &&
              previous[item.id]?.day != day) {
            next = next._record(day, {item.id!: item.cents});
            changes.add('核对余额 · $label　${money(item.cents)}');
          }
        }
      }
    }
    if (changes.isEmpty) return this;
    final nextAssets = [
      for (final asset in next.assets)
        (
          id: asset.id,
          source: renamedSources[asset.source] ?? asset.source,
          kind: renamedAssets[asset.id]?.kind ?? asset.kind,
          product: renamedAssets[asset.id]?.product ?? asset.product,
          archivedOn: asset.archivedOn,
        ),
    ];
    if (renamedAssets.isNotEmpty) {
      _validateRenamedAssets(nextAssets, next.entries, renamedAssets.keys);
    }
    final event = (
      day: day,
      savedAt: (savedAt ?? DateTime.now()).toUtc(),
      changes: List<String>.unmodifiable(changes),
    );
    return Ledger._(
      nextAssets,
      next.entries,
      List.unmodifiable([
        for (final mark in marks)
          (
            name: renamedSources[mark.name] ?? mark.name,
            day: mark.day,
            active: mark.active,
          ),
      ]),
      List.unmodifiable([...updates, event]),
      goals,
    )._settleGoal();
  }
}

void _validateRenamedAssets(
  List<Asset> assets,
  List<Entry> entries,
  Iterable<String> renamedIds,
) {
  final starts = <String, String>{};
  for (final entry in entries) {
    final start = starts[entry.assetId];
    if (start == null || entry.day.compareTo(start) < 0) {
      starts[entry.assetId] = entry.day;
    }
  }
  final byId = {for (final asset in assets) asset.id: asset};
  for (final id in renamedIds) {
    final asset = byId[id]!;
    final start = starts[id]!;
    final overlap = assets.any((other) {
      if (other.id == id ||
          other.source != asset.source ||
          other.kind != asset.kind ||
          other.product != asset.product) {
        return false;
      }
      final otherStart = starts[other.id];
      if (otherStart == null) return false;
      final sharedStart = start.compareTo(otherStart) < 0 ? otherStart : start;
      return (asset.archivedOn == null ||
              sharedStart.compareTo(asset.archivedOn!) < 0) &&
          (other.archivedOn == null ||
              sharedStart.compareTo(other.archivedOn!) < 0);
    });
    if (overlap) {
      throw FormatException('“${assetLabel(asset)}”与其他日期的资产重名，请使用不同的名称');
    }
  }
}

String _itemLabel(String source, DraftItem item) =>
    [source, item.kind, if (item.product.isNotEmpty) item.product].join(' · ');
