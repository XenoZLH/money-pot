import 'package:material_ui/material_ui.dart';
import 'balance.dart';
import 'ledger.dart';
import 'palette.dart';

class SavingsPanel extends StatelessWidget {
  const SavingsPanel({
    super.key,
    required this.ledger,
    required this.day,
    required this.total,
    required this.onStart,
    this.onDetails,
  });
  final Ledger ledger;
  final String day;
  final int total;
  final VoidCallback onStart;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final visible = ledger.goals.where((g) => g.start.compareTo(day) <= 0);
    final current = visible.lastOrNull;
    final reached =
        current?.achieved != null && current!.achieved!.compareTo(day) <= 0;
    final canStart =
        current == ledger.goals.lastOrNull && (current == null || reached);
    final action = canStart ? onStart : onDetails;
    final progress = current == null
        ? 0.0
        : reached
        ? 1.0
        : (total / current.target).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: mint,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: action,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        reached
                            ? Icons.emoji_events_outlined
                            : Icons.savings_outlined,
                        color: green,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          current == null
                              ? '攒钱成就'
                              : reached
                              ? '目标达成！'
                              : '正在攒钱',
                          style: numberStyle,
                        ),
                      ),
                      if (action != null)
                        const Icon(Icons.chevron_right, color: green),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (current == null)
                    Text(canStart ? '定个小目标，开始攒钱吧！' : '这一天还没有攒钱目标。')
                  else ...[
                    Text(
                      '目标 ${money(current.target)}',
                      style: numberStyle.copyWith(fontSize: 22, color: green),
                    ),
                    const SizedBox(height: 10),
                    Tooltip(
                      message: '已完成 ${(progress * 100).toStringAsFixed(1)}%',
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        color: green,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      reached
                          ? '用时 ${savingDays(current.start, current.achieved!)} 天${canStart ? ' · 开启新目标' : ''}'
                          : '还差 ${money((current.target - total).clamp(0, current.target))} · 已攒 ${savingDays(current.start, day)} 天',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (onDetails == null) ...[
          const SizedBox(height: 18),
          BookPanel(
            title: '成就足迹',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!visible.any(
                  (g) => g.achieved != null && g.achieved!.compareTo(day) <= 0,
                ))
                  const Text('首枚成就，等你点亮。', style: smallLabel),
                for (final g in visible.toList().reversed)
                  if (g.achieved != null && g.achieved!.compareTo(day) <= 0)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.emoji_events_outlined,
                        color: green,
                      ),
                      title: Text(money(g.target)),
                      subtitle: Text('${g.start} → ${g.achieved}'),
                      trailing: Text('${savingDays(g.start, g.achieved!)} 天'),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class GoalDialog extends StatefulWidget {
  const GoalDialog({super.key, required this.day, required this.onSave});
  final String day;
  final Future<void> Function(int target) onSave;
  @override
  State<GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<GoalDialog> {
  final amount = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final target = parseBalance(amount.text);
    if (target == null || target <= 0) {
      setState(() => error = '请输入大于零的金额，最多两位小数');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.onSave(target);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '保存失败 · $e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('设置攒钱目标'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('从 ${widget.day} 开始，想攒到多少总资产？'),
          const SizedBox(height: 14),
          TextField(
            controller: amount,
            autofocus: true,
            enabled: !busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => save(),
            decoration: InputDecoration(labelText: '目标金额（元）', errorText: error),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: busy ? null : save, child: const Text('开启目标')),
      ],
    ),
  );
}
