import 'package:material_ui/material_ui.dart';
import 'chart_data.dart';
import 'ledger.dart';
import 'palette.dart';
import 'trend_chart.dart';

enum _Range {
  all('全部'),
  year('近一年'),
  halfYear('近6个月'),
  custom('自定义');

  const _Range(this.label);
  final String label;
}

class OverviewTrend extends StatefulWidget {
  const OverviewTrend({super.key, required this.history, required this.day});
  final List<Total> history;
  final String day;
  @override
  State<OverviewTrend> createState() => _OverviewTrendState();
}

class _OverviewTrendState extends State<OverviewTrend> {
  _Range range = _Range.all;
  ChartPeriod? custom;
  ChartPeriod get period => switch (range) {
    _Range.all => (
      start: widget.history.firstOrNull?.day ?? widget.day,
      end: widget.day,
    ),
    _Range.year => (start: monthsBefore(widget.day, 12), end: widget.day),
    _Range.halfYear => (start: monthsBefore(widget.day, 6), end: widget.day),
    _Range.custom => custom!,
  };

  @override
  void didUpdateWidget(OverviewTrend old) {
    super.didUpdateWidget(old);
    if (range == _Range.custom && custom!.end.compareTo(widget.day) > 0)
      range = _Range.all;
  }

  Future<void> choose(_Range next) async {
    if (next == _Range.custom) {
      final result = await showDialog<ChartPeriod>(
        context: context,
        builder: (_) => RangeDialog(
          initial: range == _Range.custom ? custom! : period,
          through: widget.day,
        ),
      );
      if (!mounted || result == null) return;
      custom = result;
    }
    setState(() => range = next);
  }

  @override
  Widget build(BuildContext context) => BookPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 4,
          children: [
            for (final option in _Range.values)
              ChoiceChip(
                label: Text(option.label),
                selected: range == option,
                showCheckmark: false,
                selectedColor: mint,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => choose(option),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TrendChart(
          values: widget.history,
          period: period,
          title: '总资产趋势',
          height: 275,
        ),
      ],
    ),
  );
}

class RangeDialog extends StatefulWidget {
  const RangeDialog({required this.initial, required this.through});
  final ChartPeriod initial;
  final String through;
  @override
  State<RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<RangeDialog> {
  late final start = TextEditingController(text: widget.initial.start);
  late final end = TextEditingController(text: widget.initial.end);
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    start.dispose();
    end.dispose();
    super.dispose();
  }

  Widget field(String label, TextEditingController input) => TextFormField(
    key: ValueKey(input == start ? 'range-start' : 'range-end'),
    controller: input,
    decoration: InputDecoration(
      labelText: label,
      hintText: 'YYYY-MM-DD',
      suffixIcon: IconButton(
        tooltip: '选择$label',
        icon: const Icon(Icons.calendar_month_outlined),
        onPressed: () async {
          final upper = DateTime.parse(widget.through);
          final typed = DateTime.tryParse(input.text.trim());
          final initial =
              typed != null && !typed.isAfter(upper) && typed.year >= 1
              ? typed
              : upper;
          final date = await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: DateTime(0),
            lastDate: upper,
            helpText: label,
            cancelText: '取消',
            confirmText: '确定',
          );
          if (mounted && date != null) input.text = dayOf(date);
        },
      ),
    ),
    validator: (value) {
      final day = value?.trim() ?? '';
      if (!validDay(day)) return '请按 YYYY-MM-DD 填写有效日期';
      if (day.compareTo(widget.through) > 0)
        return '日期须在 ${widget.through} 或之前';
      if (input == end && day.compareTo(start.text.trim()) < 0)
        return '结束日期须在开始日期当天或之后';
      return null;
    },
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('自定义时间范围'),
    scrollable: true,
    content: SizedBox(
      width: 320,
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field('开始日期', start),
            const SizedBox(height: 16),
            field('结束日期', end),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate())
            Navigator.pop(context, (
              start: start.text.trim(),
              end: end.text.trim(),
            ));
        },
        child: const Text('应用'),
      ),
    ],
  );
}
