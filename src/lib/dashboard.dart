import 'package:material_ui/material_ui.dart';
import 'balance.dart';
import 'ledger.dart';
import 'palette.dart';
import 'trend_range.dart';
import 'chart_data.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.day,
    required this.history,
    required this.savings,
    required this.onDay,
    required this.onHistory,
  });
  final Widget savings;
  final String day;
  final List<Total> history;
  final ValueChanged<String> onDay;
  final VoidCallback onHistory;
  @override
  State<Dashboard> createState() => _DashboardState();
}

enum _GrowthRange {
  all('自首次记录'),
  year('本年累计'),
  half('近6个月累计'),
  custom('自定义时间');

  const _GrowthRange(this.label);
  final String label;
}

class _DashboardState extends State<Dashboard> {
  _GrowthRange range = _GrowthRange.all;
  ChartPeriod? custom;
  ChartPeriod get period {
    final end = widget.day;
    return switch (range) {
      _GrowthRange.all => (
        start: widget.history.firstOrNull?.day ?? end,
        end: end,
      ),
      _GrowthRange.year => (start: '${end.substring(0, 4)}-01-01', end: end),
      _GrowthRange.half => (start: monthsBefore(end, 6), end: end),
      _GrowthRange.custom => custom!,
    };
  }

  @override
  void didUpdateWidget(Dashboard old) {
    super.didUpdateWidget(old);
    if (range == _GrowthRange.custom && custom!.end.compareTo(widget.day) > 0)
      range = _GrowthRange.all;
  }

  Future<void> selectRange(_GrowthRange next) async {
    if (next == _GrowthRange.custom) {
      final result = await showDialog<ChartPeriod>(
        context: context,
        builder: (_) => RangeDialog(
          initial: custom != null && custom!.end.compareTo(widget.day) <= 0
              ? custom!
              : period,
          through: widget.day,
        ),
      );
      if (!mounted || result == null) return;
      custom = result;
    }
    setState(() => range = next);
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    final day = widget.day;
    final total = history.lastOrNull?.cents ?? 0;
    final base = previousMonthEnd(history, day);
    final values = pointsForPeriod(history, period);
    final initial = values.firstOrNull?.cents;
    final growth = initial == null || initial == 0
        ? null
        : (values.last.cents - initial) * 100 / initial;
    final metrics = [
      ('当前资产', money(total), '人民币 · 截至所选日期'),
      (
        '本月增加',
        base == null ? '—' : signedMoney(total - base),
        base == null ? '暂无上月末余额' : '较上月末余额',
      ),
      (
        '累计增长',
        growth == null
            ? '—'
            : '${growth > 0 ? '+' : ''}${growth.toStringAsFixed(1)}%',
        range.label,
      ),
    ];
    final cards = [
      for (final (i, m) in metrics.indexed)
        BookPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.$1, style: smallLabel),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  m.$2,
                  key: i == 0 ? const ValueKey('book-total') : null,
                  style: numberStyle.copyWith(
                    fontSize: 32,
                    height: 1.15,
                    color: green,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (i != 2)
                Text(m.$3, style: smallLabel)
              else
                PopupMenuButton<_GrowthRange>(
                  key: const ValueKey('growth-range'),
                  tooltip:
                      '选择增长率区间 · ${period.start} 至 ${period.end}${growth == null ? ' · 缺少非零期初余额' : ''}',
                  initialValue: range,
                  onSelected: selectRange,
                  itemBuilder: (_) => [
                    for (final r in _GrowthRange.values)
                      PopupMenuItem(value: r, child: Text(r.label)),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(range.label, style: smallLabel)),
                      const Icon(Icons.expand_more, size: 16, color: green),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ];
    final chart = OverviewTrend(history: history, day: day);
    final recent = BookPanel(
      title: '最近记录',
      action: TextButton(
        onPressed: widget.onHistory,
        child: const Text('查看历史'),
      ),
      child: Column(
        children: [
          if (history.isEmpty)
            const Text('保存第一条记录后，可查看每日资产总额。', style: smallLabel),
          for (final t in history.reversed.take(5))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: () => widget.onDay(t.day),
              title: Text(t.day, style: const TextStyle(fontSize: 15)),
              trailing: Text(
                money(t.cents),
                style: numberStyle.copyWith(fontSize: 15),
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (box.maxWidth >= 620)
            Row(
              children: [
                for (final (i, c) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: c),
                ],
              ],
            )
          else ...[
            cards.first,
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: cards[1]),
                const SizedBox(width: 10),
                Expanded(child: cards[2]),
              ],
            ),
          ],
          const SizedBox(height: 18),
          widget.savings,
          const SizedBox(height: 18),
          chart,
          const SizedBox(height: 18),
          recent,
        ],
      ),
    );
  }
}
