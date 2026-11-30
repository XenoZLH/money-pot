import 'package:material_ui/material_ui.dart';
import 'ledger.dart';
import 'palette.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.ledger, required this.onDay});
  final Ledger ledger;
  final ValueChanged<String> onDay;
  @override
  Widget build(BuildContext context) {
    // Insertion order also resolves ties between saves within the same clock tick.
    final items = ledger.updates.indexed.toList()
      ..sort((a, b) {
        final ta = a.$2.savedAt, tb = b.$2.savedAt;
        if (ta == null && tb != null) return 1;
        if (ta != null && tb == null) return -1;
        final order = ta != null && tb != null
            ? tb.compareTo(ta)
            : b.$2.day.compareTo(a.$2.day);
        return order == 0 ? b.$1.compareTo(a.$1) : order;
      });
    return BookPanel(
      title: '更新日志',
      child: Column(
        children: [
          if (items.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('保存记录后，这里会列出每次修改和保存时间。', style: smallLabel),
            ),
          for (final (index, event) in items)
            ExpansionTile(
              key: PageStorageKey('update-$index'),
              tilePadding: EdgeInsets.zero,
              title: Text(
                event.savedAt == null
                    ? '旧版余额 · ${event.day}'
                    : event.savedAt!.toLocal().toString().split('.').first,
                key: ValueKey('event-$index'),
                style: numberStyle,
              ),
              subtitle: Text(
                event.savedAt == null
                    ? '原账本未记录保存时间'
                    : '账本日期 ${event.day}　·　${event.changes.length} 项修改',
              ),
              childrenPadding: const EdgeInsets.only(bottom: 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final change in event.changes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(change),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => onDay(event.day),
                    child: const Text('查看当日总览'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
