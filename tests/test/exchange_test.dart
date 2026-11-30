import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_pot/ledger.dart';
import 'package:money_pot/ledger_exchange.dart';
import 'package:money_pot/ledger_store.dart';

void main() {
  const first = '2026-04-30', last = '2026-05-31';
  late Directory root;
  late LedgerStore store;
  late File json;
  late Ledger fixture;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('money-pot-exchange-');
    store = LedgerStore(Directory.fromUri(root.uri.resolve('book/')));
    json = File.fromUri(root.uri.resolve('完整备份.json'));
    fixture = const Ledger.empty().commitDraft(first, {
      '银行': [(id: null, kind: '现金', product: '', cents: 123456)],
      '钱包': [(id: null, kind: '余额', product: '', cents: 4321)],
      '空来源': [],
    }, savedAt: DateTime.utc(2026, 5, 1));
    final draft = fixture.draftFor(last)..remove('钱包');
    fixture = fixture.commitDraft(
      last,
      draft,
      savedAt: DateTime.utc(2026, 6, 1, 8),
    );
    final revised = fixture.draftFor(last);
    final id = revised['银行']!.single.id;
    revised['银行'] = [(id: id, kind: '现金', product: '', cents: 128888)];
    fixture = fixture.commitDraft(
      last,
      revised,
      savedAt: DateTime.utc(2026, 6, 1, 9),
    );
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'full backup restores over a different book and cold-opens with identical history and totals',
    () async {
      final other = const Ledger.empty().addAsset('临时', '现金', '', last, 900);
      await store.save(const Ledger.empty(), fixture);
      await exportLedger(store, json, ExportFormat.json);
      await store.save(fixture, other);
      final preview = await readBackup(json);
      expect((await store.load()).toJson(), other.toJson());
      // The confirmed version must be the one previewed even if the file changes.
      await json.writeAsString('{}');
      await store.save(other, preview);
      final reopened = await LedgerStore(store.directory).load();
      expect(reopened.trend(last), [
        (day: first, cents: 127777),
        (day: last, cents: 128888),
      ]);
      expect(reopened.trend(last), fixture.trend(last));
      expect(reopened.toJson()['updates'], fixture.toJson()['updates']);
      expect(reopened.updates, hasLength(3));
      expect(reopened.draftFor(last).keys, contains('空来源'));
      expect(reopened.assets.where((a) => a.archivedOn != null), hasLength(1));
      expect(reopened.toJson(), fixture.toJson());
      expect((await readBackup(store.backup)).toJson(), other.toJson());
    },
  );

  test(
    'invalid, newer and inconsistent backups fail before touching the ledger; v1 and empty are supported',
    () async {
      await store.save(const Ledger.empty(), fixture);
      final bytes = await store.primary.readAsBytes();
      for (final text in [
        '{',
        '{"version":3}',
        jsonEncode({...fixture.toJson(), 'version': 4}),
        jsonEncode({
          ...fixture.toJson(),
          'sources': [
            {'name': '银行', 'date': last, 'active': true},
            {'name': '银行', 'date': last, 'active': false},
          ],
        }),
        jsonEncode({
          ...fixture.toJson(),
          'balances': [
            {'assetId': 'missing', 'date': last, 'cents': 1},
          ],
        }),
      ]) {
        await json.writeAsString(text);
        await expectLater(readBackup(json), throwsFormatException);
        expect(await store.primary.readAsBytes(), bytes);
      }
      await json.writeAsString(
        '\uFEFF' + jsonEncode({...fixture.toJson(), 'version': 1}),
      );
      expect(
        (await readBackup(json)).updates.every((e) => e.savedAt == null),
        isTrue,
      );
      await store.save(fixture, const Ledger.empty());
      await exportLedger(store, json, ExportFormat.json);
      expect((await readBackup(json)).toJson(), const Ledger.empty().toJson());
    },
  );

  test(
    'CSV has Excel-compatible BOM, CRLF, numeric amounts and escaped text',
    () async {
      final awkward = const Ledger.empty()
          .addAsset('银行,"一"\n二', '=1+1', '', last, 1205)
          .record(first, {'a1': 0});
      final csv = File.fromUri(root.uri.resolve('余额.csv'));
      await store.save(const Ledger.empty(), awkward);
      await exportLedger(store, csv, ExportFormat.csv);
      final bytes = await csv.readAsBytes();
      expect(bytes.take(3), [239, 187, 191]);
      expect(
        utf8.decode(bytes),
        '日期,资产编号,来源,种类,产品名称,余额（元）\r\n'
        '2026-04-30,"a1","银行,""一""\n二","\'=1+1","",0.00\r\n'
        '2026-05-31,"a1","银行,""一""\n二","\'=1+1","",12.05\r\n',
      );
      expect(balanceCsv(const Ledger.empty()).split('\r\n'), hasLength(2));
    },
  );

  test(
    'export cannot replace the active ledger or its previous copy',
    () async {
      await store.save(const Ledger.empty(), fixture);
      await store.save(fixture, fixture);
      for (final target in [store.primary, store.backup]) {
        await expectLater(
          exportLedger(store, target, ExportFormat.csv),
          throwsFormatException,
        );
        expect((await readBackup(target)).toJson(), fixture.toJson());
      }
    },
  );

  test(
    'recovery keeps the damaged bytes and valid previous copy and detects concurrent repairs',
    () async {
      await store.save(const Ledger.empty(), fixture);
      await store.save(fixture, fixture);
      await store.primary.writeAsString('{');
      final commit = await store.prepareRecovery();
      await store.primary.writeAsString('changed');
      await expectLater(commit(fixture), throwsFormatException);
      final retry = await store.prepareRecovery();
      await retry(fixture);
      final preserved = await store.directory
          .list()
          .where((e) => e is Directory)
          .single;
      expect(
        await File.fromUri(preserved.uri.resolve('ledger.json')).readAsString(),
        'changed',
      );
      expect((await readBackup(store.backup)).toJson(), fixture.toJson());
      expect((await store.load()).toJson(), fixture.toJson());
      await expectLater(store.prepareRecovery(), throwsFormatException);
      await store.primary.delete();
      final restoreMissing = await store.prepareRecovery();
      await restoreMissing(fixture);
      expect((await store.load()).toJson(), fixture.toJson());
    },
  );
}
