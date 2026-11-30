part of 'ledger.dart';

typedef DraftItem = ({String? id, String kind, String product, int cents});
typedef SourceDraft = Map<String, List<DraftItem>>;

extension RecordEditing on Ledger {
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
  }) {
    if (!validDay(day)) throw const FormatException('日期无效');
    final current = draftFor(day);
    final previous = snapshot(day);
    var next = this;
    final marks = [...sources];
    final changes = <String>[];
    void mark(String name, bool active) {
      marks.removeWhere((s) => s.name == name && s.day == day);
      marks.add((name: name, day: day, active: active));
    }

    for (final name in {...current.keys, ...draft.keys}) {
      if (name.trim().isEmpty) throw const FormatException('来源名称不能为空');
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
          '删除种类 · ${_itemLabel(name, item)}　${money(item.cents)} → ${money(0)}',
        );
      }
      final seen = <(String, String)>{};
      final before = {for (final i in old) i.id: i};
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
        final label = _itemLabel(name, item);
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
          final prior = before[item.id];
          if (prior == null) throw const FormatException('资产不属于当前来源');
          if (prior.cents != item.cents) {
            next = next._record(day, {item.id!: item.cents});
            changes.add(
              '修改余额 · $label　${money(prior.cents)} → ${money(item.cents)}',
            );
          } else if (confirmedSources.contains(name) &&
              previous[item.id]?.day != day) {
            next = next._record(day, {item.id!: item.cents});
            changes.add('核对余额 · $label　${money(item.cents)}');
          }
        }
      }
    }
    if (changes.isEmpty) return this;
    final event = (
      day: day,
      savedAt: (savedAt ?? DateTime.now()).toUtc(),
      changes: List<String>.unmodifiable(changes),
    );
    return Ledger._(
      next.assets,
      next.entries,
      List.unmodifiable(marks),
      List.unmodifiable([...updates, event]),
      goals,
    )._settleGoal();
  }
}

String _itemLabel(String source, DraftItem item) =>
    [source, item.kind, if (item.product.isNotEmpty) item.product].join(' · ');
