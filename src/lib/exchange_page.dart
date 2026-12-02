import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'balance.dart';
import 'ledger.dart';
import 'ledger_exchange.dart';
import 'ledger_store.dart';
import 'palette.dart';

const _dialogs = MethodChannel('money_pot/files');

class ExchangePage extends StatefulWidget {
  const ExchangePage({
    super.key,
    required this.store,
    required this.book,
    required this.onRestored,
  });
  final LedgerStore store;
  final Ledger? book;
  final ValueChanged<Ledger> onRestored;

  @override
  State<ExchangePage> createState() => _ExchangePageState();
}

class _ExchangePageState extends State<ExchangePage> {
  late Ledger? book = widget.book;
  bool busy = false;
  String? message;
  bool failed = false;

  Future<void> run(Future<String?> Function() operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      message = null;
    });
    try {
      message = await operation();
    } catch (error) {
      failed = true;
      message = error is FormatException
          ? '文件校验失败或账本已变更：${error.message}'
          : '文件操作失败：$error';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> export(ExportFormat format) async {
    final path = await _dialogs.invokeMethod<String>(
      format == ExportFormat.json ? 'saveJson' : 'saveCsv',
    );
    if (path == null) return null;
    await exportLedger(widget.store, File(path), format);
    return '已导出到 $path';
  }

  Future<String?> restore() async {
    final before = book;
    final commit = before == null
        ? await widget.store.prepareRecovery()
        : (Ledger next) => widget.store.save(before, next);
    final path = await _dialogs.invokeMethod<String>('openJson');
    if (path == null) return null;
    final file = File(path);
    final preview = await readBackup(file);
    if (!mounted) return null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _RestorePreview(file: file, book: preview, current: before),
    );
    if (confirmed != true || !mounted) return null;
    await commit(preview);
    if (!mounted) return null;
    book = preview;
    widget.onRestored(preview);
    return '账本已恢复，共 ${preview.entries.length} 条余额记录、${preview.updates.length} 条更新历史。';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('数据管理')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (book != null) ...[
                    BookPanel(
                      title: '导出',
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.inventory_2_outlined),
                            title: const Text('导出 JSON 备份'),
                            subtitle: const Text('完整账本，包含来源、余额和每次更新的历史。'),
                            onTap: busy
                                ? null
                                : () => run(() => export(ExportFormat.json)),
                          ),
                          const Divider(),
                          ListTile(
                            leading: const Icon(Icons.table_chart_outlined),
                            title: const Text('导出余额 CSV'),
                            subtitle: const Text('按日期导出全部余额记录，可用 Excel 打开。'),
                            onTap: busy
                                ? null
                                : () => run(() => export(ExportFormat.csv)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  BookPanel(
                    title: '恢复',
                    child: ListTile(
                      leading: const Icon(Icons.restore),
                      title: const Text('从 JSON 恢复'),
                      subtitle: const Text('选择备份并预览，确认后替换本机账本。'),
                      onTap: busy ? null : () => run(restore),
                    ),
                  ),
                  if (message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Semantics(
                        liveRegion: true,
                        child: SelectionArea(
                          child: Text(
                            message!,
                            style: TextStyle(
                              color: failed
                                  ? Theme.of(context).colorScheme.error
                                  : green,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RestorePreview extends StatelessWidget {
  const _RestorePreview({
    required this.file,
    required this.book,
    required this.current,
  });
  final File file;
  final Ledger book;
  final Ledger? current;

  @override
  Widget build(BuildContext context) {
    final days = {
      for (final e in book.entries) e.day,
      for (final u in book.updates) u.day,
      for (final s in book.sources) s.day,
    }.toList()..sort();
    final total = days.isEmpty
        ? 0
        : book.trend(days.last).lastOrNull?.cents ?? 0;
    return AlertDialog(
      title: const Text('恢复预览'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionArea(child: Text(file.path, style: smallLabel)),
            const SizedBox(height: 16),
            Text(
              '期末总资产　${money(total)}',
              style: const TextStyle(
                fontSize: 20,
                color: green,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(days.isEmpty ? '空账本' : '记录日期　${days.first} 至 ${days.last}'),
            Text('资产项目　${book.assets.length} 项'),
            Text('余额记录　${book.entries.length} 条'),
            Text('攒钱目标　${book.goals.length} 个'),
            Text('更新历史　${book.updates.length} 条'),
            const SizedBox(height: 16),
            Text(
              current == null
                  ? '确认后将此备份恢复为本机账本。'
                  : '确认后将替换本机的 ${current!.entries.length} 条余额记录和 ${current!.updates.length} 条更新历史。${current!.entries.isNotEmpty || current!.sources.isNotEmpty || current!.updates.isNotEmpty || current!.assets.isNotEmpty ? '原账本将保留在 ledger.previous.json。' : ''}',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('确认恢复'),
        ),
      ],
    );
  }
}
