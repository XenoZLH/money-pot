import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/ledger_store.dart';

void main() {
  const first = '2025-05-01', later = '2025-05-15';
  const money = (id: null, kind: '活期', product: '', cents: 12345);
  test('a newly backdated kind ends when its source was deleted', () {
    final firstBook = const Ledger.empty().commitDraft(first, {
      '银行': [money],
    });
    final closed = firstBook.commitDraft(later, {});
    final day = '2025-05-10';
    final draft = closed.draftFor(day);
    draft['银行']!.add((id: null, kind: '理财', product: '', cents: 900));
    final corrected = closed.commitDraft(day, draft);
    expect(corrected.trend(day).last.cents, 13245);
    expect(corrected.trend(later).last.cents, 0);
    expect(corrected.draftFor(later), isEmpty);
  });
  test('empty sources, multiple kinds, removal and roundtrip', () {
    final begin = const Ledger.empty().commitDraft(first, {
      '银行': [],
      '钱包': [money, (id: null, kind: '理财', product: 'A', cents: 500)],
    });
    expect(begin.draftFor(first)['银行'], isEmpty);
    expect(begin.updates.length, 1);
    final draft = begin.draftFor(later)..remove('钱包');
    final next = begin.commitDraft(later, draft);
    expect(next.draftFor(later).keys, ['银行']);
    expect(next.trend(later).last.cents, 0);
    expect(next.draftFor(first)['钱包']!.length, 2);
    final restored = Ledger.fromJson(next.toJson());
    expect(restored.toJson(), next.toJson());
    expect(restored.draftFor(first), begin.draftFor(first));
    expect(
      identical(next.commitDraft(later, next.draftFor(later)), next),
      isTrue,
    );
  });
  test('two saves for one day retain both changes and actual save times', () {
    final now = DateTime.utc(2026, 1, 3, 9, 15);
    final one = const Ledger.empty().commitDraft(first, {
      '钱包': [money],
    }, savedAt: now);
    final two = one.commitDraft(first, {
      '钱包': [(id: 'a1', kind: '活期', product: '', cents: 12350)],
    }, savedAt: now.add(const Duration(minutes: 1)));
    expect(two.entries.single.cents, 12350);
    expect(two.updates.length, 2);
    expect(two.updates.last.savedAt, now.add(const Duration(minutes: 1)));
    expect(two.updates.last.changes.single, contains('¥123.45 → ¥123.50'));
    final checked = two.commitDraft(
      later,
      two.draftFor(later),
      confirmedSources: {'钱包'},
    );
    expect(checked.entries.length, 2);
    expect(checked.updates.last.changes.single, contains('核对余额'));
    expect(() => checked.commitDraft(first, {}), throwsFormatException);
  });
  test(
    'renaming keeps IDs, historical balances and the original update log',
    () {
      final book = const Ledger.empty()
          .commitDraft(first, {
            '银行': [money],
            '现金': [],
          })
          .record(later, {'a1': 25000});
      const day = '2025-05-10';
      final draft = book.draftFor(day);
      draft['银行']![0] = (id: 'a1', kind: '储蓄', product: '工资卡', cents: 12345);
      final result = book.commitDraft(
        day,
        draft,
        sourceRenames: {'银行': '储蓄银行', '现金': '备用现金'},
        confirmedSources: {'银行'},
      );
      final fresh = Ledger.fromJson(result.toJson());
      expect(fresh.entries, book.entries);
      expect(fresh.trend(later), book.trend(later));
      expect(fresh.assets.single.id, 'a1');
      expect(fresh.draftFor(first)['储蓄银行']!.single, draft['银行']!.single);
      expect(fresh.draftFor(first)['备用现金'], isEmpty);
      expect(fresh.draftFor(later)['储蓄银行']!.single.cents, 25000);
      expect(fresh.updates.first.changes, book.updates.first.changes);
      expect(fresh.updates.last.changes, [
        '来源改名 · 银行 → 储蓄银行',
        '资产改名 · 储蓄银行 · 活期 → 储蓄银行 · 储蓄 · 工资卡',
        '来源改名 · 现金 → 备用现金',
      ]);
    },
  );
  test('renames cannot merge different sources or overlapping assets', () {
    final book = const Ledger.empty()
        .commitDraft(first, {
          '银行': [money],
          '钱包': [],
        })
        .addAsset('银行', '定期', '', later, 30000);
    final draft = book.draftFor(first);
    expect(
      () => book.commitDraft(first, draft, sourceRenames: {'银行': '钱包'}),
      throwsFormatException,
    );
    draft['银行']![0] = (id: 'a1', kind: '定期', product: '', cents: 12345);
    expect(() => book.commitDraft(first, draft), throwsFormatException);

    final disjoint = book.archive('a1', '2025-05-08');
    expect(disjoint.commitDraft(first, draft).assets.first.kind, '定期');
  });
  test(
    'legacy open is read-only; first save preserves v1 bytes as backup',
    () async {
      final dir = await Directory.systemTemp.createTemp('money-pot-v1-');
      addTearDown(() => dir.delete(recursive: true));
      final store = LedgerStore(dir);
      final old =
          const Ledger.empty().addAsset('银行', '现金', '', first, 888).toJson()
            ..['version'] = 1
            ..remove('sources')
            ..remove('updates');
      final json = jsonEncode(old);
      await store.primary.writeAsString(json);
      final book = await store.load();
      expect(book.updates.single.savedAt, isNull);
      expect(await store.primary.readAsString(), json);
      final next = book.commitDraft(later, book.draftFor(later)..['空来源'] = []);
      await store.save(book, next);
      expect(await store.backup.readAsString(), json);
      final fresh = await store.load();
      expect(fresh.updates.length, 2);
      expect(fresh.updates.first.savedAt, isNull);
      expect(fresh.trend(later).last.cents, 888);
      expect(fresh.draftFor(later)['空来源'], isEmpty);
    },
  );
}
