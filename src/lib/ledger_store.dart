import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show listEquals;

import 'ledger.dart';

class LedgerStore {
  LedgerStore(this.directory);
  factory LedgerStore.local() {
    final environment = Platform.environment;
    final custom = environment['MONEY_POT_DATA_DIR'];
    if (custom != null && custom.isNotEmpty) {
      return LedgerStore(Directory(custom));
    }
    if (Platform.isMacOS) {
      final home = environment['HOME'];
      if (home != null && home.isNotEmpty) {
        return LedgerStore(
          Directory('$home/Library/Application Support/MoneyPot'),
        );
      }
    } else if (Platform.isWindows) {
      final local = environment['LOCALAPPDATA'];
      if (local != null && local.isNotEmpty) {
        return LedgerStore(
          Directory('$local${Platform.pathSeparator}MoneyPot'),
        );
      }
    }
    throw const FileSystemException('无法定位用户数据目录');
  }
  final Directory directory;
  File file(String name) => File.fromUri(directory.absolute.uri.resolve(name));
  File get primary => file('ledger.json');
  File get backup => file('ledger.previous.json');
  static const workingNames = {
    'ledger.json',
    'ledger.previous.json',
    'ledger.lock',
    'ledger.next.tmp',
    'ledger.previous.tmp',
  };

  Future<Ledger> load() async {
    try {
      return Ledger.fromJson(jsonDecode(await primary.readAsString()));
    } on PathNotFoundException {
      if (await backup.exists())
        throw const FormatException('主账本缺失，请检查同目录的 ledger.previous.json');
      return const Ledger.empty();
    }
  }

  Future<void> _underLock(Future<void> Function() action) async {
    await directory.create(recursive: true);
    final lock = await file('ledger.lock').open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      await action();
    } finally {
      await lock.close();
    }
  }

  Future<void> save(Ledger before, Ledger after) => _underLock(() async {
    final current = await load();
    if (jsonEncode(current.toJson()) != jsonEncode(before.toJson())) {
      throw const FormatException('账本已被其他窗口更新，请取消编辑并重新打开账本');
    }
    final next = await _stage(after);
    if (await primary.exists()) {
      final tempBackup = file('ledger.previous.tmp');
      await tempBackup.writeAsBytes(await primary.readAsBytes(), flush: true);
      await tempBackup.rename(backup.path);
    }
    await next.rename(primary.path);
  });

  Future<File> _stage(Ledger ledger) async {
    final next = file('ledger.next.tmp');
    await next.writeAsString(
      const JsonEncoder.withIndent('  ').convert(ledger.toJson()),
      flush: true,
    );
    return next;
  }

  // Capture the damaged file before preview. Another window may repair it
  // while the user is choosing a backup.
  Future<Future<void> Function(Ledger)> prepareRecovery() async {
    Future<List<int>?> bytes() async {
      try {
        return await primary.readAsBytes();
      } on PathNotFoundException {
        return null;
      }
    }

    final original = await bytes();
    Future<void> replaceDamaged(Ledger book) => _underLock(() async {
      if (!listEquals(original, await bytes())) {
        throw const FormatException('本机账本已更改，请重新读取');
      }
      final next = await _stage(book);
      if (original != null) {
        final preserved = await directory.createTemp('before-recovery-');
        await File.fromUri(
          preserved.uri.resolve('ledger.json'),
        ).writeAsBytes(original, flush: true);
      }
      await next.rename(primary.path);
    });
    if (original != null) {
      try {
        Ledger.fromJson(jsonDecode(utf8.decode(original)));
      } on FormatException {
        return replaceDamaged;
      }
      throw const FormatException('本机账本已可读取，请重新读取');
    }
    return replaceDamaged;
  }
}
