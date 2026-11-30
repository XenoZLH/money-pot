import 'dart:convert';
import 'dart:io';

import 'balance.dart';
import 'ledger.dart';
import 'ledger_store.dart';

enum ExportFormat { json, csv }

Future<Ledger> readBackup(File source) async {
  final text = await source.readAsString();
  return Ledger.fromJson(
    jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text),
  );
}

String balanceCsv(Ledger ledger) {
  final assets = {for (final a in ledger.assets) a.id: a};
  final entries = [...ledger.entries]
    ..sort((a, b) {
      final date = a.day.compareTo(b.day);
      return date == 0 ? a.assetId.compareTo(b.assetId) : date;
    });
  String field(String value) {
    // Excel evaluates formula-like labels even in quoted CSV fields.
    final safe = RegExp(r'^[\s\uFEFF]*[=+@-]|^[\t\r\n]').hasMatch(value)
        ? "'$value"
        : value;
    return '"' + safe.replaceAll('"', '""') + '"';
  }

  final csv = StringBuffer('\uFEFF日期,资产编号,来源,种类,产品名称,余额（元）\r\n');
  for (final entry in entries) {
    final asset = assets[entry.assetId]!;
    csv.write(
      [
        entry.day,
        ...[asset.id, asset.source, asset.kind, asset.product].map(field),
        decimal(entry.cents),
      ].join(','),
    );
    csv.write('\r\n');
  }
  return csv.toString();
}

Future<void> exportLedger(
  LedgerStore store,
  File target,
  ExportFormat format,
) async {
  final directory = target.absolute.parent;
  if (await store.directory.exists() &&
      await FileSystemEntity.identical(directory.path, store.directory.path)) {
    final name = target.uri.pathSegments.last.toLowerCase().replaceFirst(
      RegExp(r'[ .]+$'),
      '',
    );
    if (LedgerStore.workingNames.contains(name)) {
      throw const FormatException('请选择其他文件名，账本工作文件由应用管理');
    }
  }
  final ledger = await store.load();
  final text = format == ExportFormat.csv
      ? balanceCsv(ledger)
      : const JsonEncoder.withIndent('  ').convert(ledger.toJson());
  // Stage beside the destination so a failed write leaves an older export intact.
  final staging = await directory.createTemp('.money-pot-export-');
  try {
    final output = File.fromUri(staging.uri.resolve('export.tmp'));
    await output.writeAsString(text, flush: true);
    await output.rename(target.path);
  } finally {
    await staging.delete(recursive: true);
  }
}
