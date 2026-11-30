import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/ledger_store.dart';

void main() {
  const first = '2026-02-01', middle = '2026-02-15', last = '2026-02-28';
  final initial = const Ledger.empty()
      .addAsset(' 自建银行 ', '现金', '', first, 10500)
      .addAsset('钱包', '产品', 'A款', last, 2000);
  test('historical correction, partial updates and zero archive', () {
    final a = initial.assets.first.id, b = initial.assets.last.id;
    final corrected = initial
        .record(last, {a: 12000})
        .record(middle, {a: 13000})
        .record(middle, {a: 14000});
    expect(corrected.trend(last), [
      (day: first, cents: 10500),
      (day: middle, cents: 14000),
      (day: last, cents: 14000),
    ]);
    expect(corrected.snapshot(middle).containsKey(b), false);
    expect(corrected.snapshot(last)[a]?.cents, 12000);
    expect(() => corrected.archive(a, middle), throwsFormatException);
    final closed = corrected.archive(a, last);
    expect(closed.trend(last).last.cents, 2000);
    expect(closed.snapshot(middle)[a]?.cents, 14000);
    expect(() => closed.record(last, {a: 1}), throwsFormatException);
    expect(Ledger.fromJson(closed.toJson()).toJson(), closed.toJson());
  });
  test(
    'rejects invalid dates, amounts, references and duplicate daily rows',
    () {
      final id = initial.assets.first.id;
      expect(
        () => initial.record('2026-02-30', {id: 1}),
        throwsFormatException,
      );
      expect(() => initial.record(last, {id: -1}), throwsFormatException);
      expect(() => initial.record(last, {'missing': 1}), throwsFormatException);
      final json = initial.toJson();
      final rows = json['balances'] as List;
      expect(
        () => Ledger.fromJson({
          ...json,
          'balances': [...rows, rows.first],
        }),
        throwsFormatException,
      );
      expect(
        () => initial.addAsset('自建银行', '现金', '', last, 0),
        throwsFormatException,
      );
    },
  );
  late Directory dir;
  late LedgerStore store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('money-pot-unit-');
    store = LedgerStore(Directory.fromUri(dir.uri.resolve('book/')));
  });
  tearDown(() => dir.delete(recursive: true));

  test(
    'failed backup write leaves the primary intact and allows retry',
    () async {
      await store.save(const Ledger.empty(), initial);
      final next = initial.record(middle, {initial.assets.first.id: 777});
      final obstruction = await Directory(
        store.file('ledger.previous.tmp').path,
      ).create();
      await expectLater(
        store.save(initial, next),
        throwsA(isA<FileSystemException>()),
      );
      expect((await store.load()).toJson(), initial.toJson());
      await obstruction.delete();
      await store.save(initial, next);
      expect((await store.load()).toJson(), next.toJson());
    },
  );

  test(
    'cold load, same-day replacement, previous copy and stale window protection',
    () async {
      final empty = await store.load();
      expect(empty.assets, isEmpty);
      await store.save(empty, initial);
      final modified = initial.record(first, {initial.assets.first.id: 11755});
      await store.save(initial, modified);
      final fresh = await LedgerStore(store.directory).load();
      expect(fresh.toJson(), modified.toJson());
      expect(fresh.trend(last).last.cents, 13755);
      expect(jsonDecode(await store.backup.readAsString()), initial.toJson());
      await expectLater(store.save(initial, initial), throwsFormatException);
      expect((await store.load()).toJson(), modified.toJson());
    },
  );
  test(
    'corruption or missing primary with a backup never opens as an empty book',
    () async {
      await store.save(const Ledger.empty(), initial);
      await store.save(initial, initial);
      final previous = await store.backup.readAsString();
      await store.primary.writeAsString('{');
      await expectLater(store.load(), throwsFormatException);
      await expectLater(store.save(initial, initial), throwsFormatException);
      expect(await store.backup.readAsString(), previous);
      await store.primary.delete();
      await expectLater(store.load(), throwsFormatException);
    },
  );
}
