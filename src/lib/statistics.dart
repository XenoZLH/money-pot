import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'balance.dart';
import 'chart_data.dart';
import 'ledger.dart';
import 'palette.dart';
import 'trend_chart.dart';

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key, required this.ledger, required this.day});
  final Ledger ledger;
  final String day;
  @override
  Widget build(BuildContext context) {
    final sources = sourceAnalyses(ledger, day);
    final amounts = [for (final s in sources) MapEntry(s.name, s.cents)];
    final total = amounts.fold(0, (n, s) => n + s.value);
    final composition = BookPanel(
      title: '资产构成',
      child: LayoutBuilder(
        builder: (context, b) {
          final ring = _CompositionRing(amounts, total);
          final legend = _Legend(
            amounts: amounts,
            total: total,
            empty: '暂无资产来源',
          );
          return b.maxWidth >= 480
              ? Row(
                  children: [
                    const SizedBox(width: 8),
                    ring,
                    const SizedBox(width: 36),
                    Expanded(child: legend),
                  ],
                )
              : Column(children: [ring, const SizedBox(height: 16), legend]);
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        composition,
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 18),
          BookPanel(
            title: '来源明细',
            child: Column(
              children: [
                for (final (i, source) in sources.indexed) ...[
                  if (i != 0) const Divider(height: 1, color: line),
                  _SourceLink(source: source, day: day, color: _color(i)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({
    required this.source,
    required this.day,
    required this.color,
  });
  final SourceAnalysis source;
  final String day;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final records = source.history;
    final previous = records.length < 2 ? null : records[records.length - 2];
    final delta = previous == null ? null : records.last.cents - previous.cents;
    final change = switch (delta) {
      null => records.isEmpty ? '暂无余额记录' : '首次记录',
      0 => '较上次持平',
      _ => '较上次 ${signedMoney(delta)}',
    };
    final name = Text(source.name, style: numberStyle.copyWith(fontSize: 17));
    final kinds = Text('${source.kinds.length} 种资产', style: smallLabel);
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        money(source.cents),
        style: numberStyle.copyWith(fontSize: 20, color: ink),
      ),
    );
    final comparison = Tooltip(
      message: previous == null
          ? change
          : '${previous.day} → ${records.last.day} · $change',
      child: Text(
        change,
        style: smallLabel.copyWith(
          color: delta != null && delta > 0 ? green : muted,
        ),
      ),
    );
    return InkWell(
      key: ValueKey('source-detail-${source.name}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => _SourceDetails(source: source, day: day),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 480;
          final spark = SizedBox(
            width: (box.maxWidth * .25).clamp(52.0, 220.0).toDouble(),
            height: 42,
            child: TrendSparkline(history: records),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      name,
                      const SizedBox(height: 3),
                      kinds,
                      if (compact) ...[
                        const SizedBox(height: 6),
                        amount,
                        comparison,
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                spark,
                if (!compact) ...[
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [amount, comparison],
                    ),
                  ),
                ],
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right, size: 20, color: muted),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SourceDetails extends StatefulWidget {
  const _SourceDetails({required this.source, required this.day});
  final SourceAnalysis source;
  final String day;
  @override
  State<_SourceDetails> createState() => _SourceDetailsState();
}

class _SourceDetailsState extends State<_SourceDetails> {
  bool hideZero = true;

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final day = widget.day;
    final period = (start: source.history.firstOrNull?.day ?? day, end: day);
    final visible = source.kindHistory.entries.where(
      (kind) => !hideZero || kind.value.last.cents != 0,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(key: ValueKey('source-back')),
        title: Text(source.name),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('截至 $day', style: smallLabel),
                  const SizedBox(height: 10),
                  _SourcePanel(source: source, day: day),
                  SwitchListTile(
                    title: const Text('自动归档'),
                    subtitle: const Text('隐藏所选日期余额为零的种类曲线'),
                    value: hideZero,
                    onChanged: (value) => setState(() => hideZero = value),
                  ),
                  if (visible.isEmpty)
                    Text(
                      source.kindHistory.isEmpty
                          ? '暂无种类记录'
                          : '当期余额均为零，关闭自动归档可查看历史走势。',
                      style: smallLabel,
                    ),
                  for (final kind in visible) ...[
                    const SizedBox(height: 14),
                    BookPanel(
                      child: TrendChart(
                        title: '${kind.key}走势',
                        values: kind.value,
                        period: period,
                        height: 140,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourcePanel extends StatelessWidget {
  const _SourcePanel({required this.source, required this.day});
  final SourceAnalysis source;
  final String day;
  @override
  Widget build(BuildContext context) {
    final curve = TrendChart(
      values: source.history,
      period: (start: source.history.firstOrNull?.day ?? day, end: day),
      title: '资产走势',
      height: 125,
    );
    final distribution = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '种类占比',
          style: TextStyle(color: ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 26,
            child: ColoredBox(
              color: paper,
              child: Row(
                children: [
                  for (final (i, g) in source.kinds.indexed)
                    if (g.value > 0)
                      Expanded(
                        flex: g.value,
                        child: Tooltip(
                          message:
                              '${g.key} · ${money(g.value)} · ${share(g.value, source.cents)}',
                          child: ColoredBox(
                            color: _color(i),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        _Legend(amounts: source.kinds, total: source.cents, empty: '暂无资产种类'),
      ],
    );
    return BookPanel(
      title: source.name,
      action: Text(
        money(source.cents),
        style: numberStyle.copyWith(color: green),
      ),
      child: LayoutBuilder(
        builder: (context, b) => b.maxWidth >= 670
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: curve),
                  const SizedBox(width: 32),
                  Expanded(child: distribution),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [curve, const SizedBox(height: 18), distribution],
              ),
      ),
    );
  }
}

Color _color(int i) => i < seriesColors.length
    ? seriesColors[i]
    : HSLColor.fromAHSL(1, (i * 137.5) % 360, 0.40, 0.46).toColor();

class _Legend extends StatelessWidget {
  const _Legend({
    required this.amounts,
    required this.total,
    required this.empty,
  });
  final List<MapEntry<String, int>> amounts;
  final int total;
  final String empty;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (amounts.isEmpty) Text(empty, style: smallLabel),
      for (final (i, g) in amounts.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Tooltip(
            message: '${g.key} · ${money(g.value)} · ${share(g.value, total)}',
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _color(i),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(g.key)),
                const SizedBox(width: 6),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(money(g.value), style: numberStyle),
                    ),
                  ),
                ),
                SizedBox(
                  width: 64,
                  child: Text(
                    share(g.value, total),
                    textAlign: TextAlign.right,
                    style: smallLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

String share(int amount, int total) =>
    '${(total == 0 ? 0 : 100 * amount / total).toStringAsFixed(1)}%';

class _CompositionRing extends StatefulWidget {
  const _CompositionRing(this.amounts, this.total);
  final List<MapEntry<String, int>> amounts;
  final int total;
  @override
  State<_CompositionRing> createState() => _CompositionRingState();
}

class _CompositionRingState extends State<_CompositionRing> {
  int? index;
  void select(Offset position) {
    const radius = 86.0;
    final p = position - const Offset(radius, radius);
    int? next;
    if (widget.total > 0 && p.distance >= radius - 25 && p.distance <= radius) {
      final fraction =
          ((math.atan2(p.dy, p.dx) + math.pi / 2) % (2 * math.pi)) /
          (2 * math.pi);
      var cumulative = 0;
      for (final (i, g) in widget.amounts.indexed) {
        cumulative += g.value;
        if (cumulative > fraction * widget.total) {
          next = i;
          break;
        }
      }
    }
    if (next != index) setState(() => index = next);
  }

  @override
  Widget build(BuildContext context) {
    final g = index != null && index! < widget.amounts.length
        ? widget.amounts[index!]
        : null;
    return Semantics(
      label: '资产来源占比，总资产 ${money(widget.total)}',
      child: MouseRegion(
        onHover: (e) => select(e.localPosition),
        onExit: (_) => setState(() => index = null),
        child: GestureDetector(
          onTapDown: (e) => select(e.localPosition),
          child: SizedBox.square(
            dimension: 172,
            child: CustomPaint(
              painter: _RingPainter(widget.amounts, widget.total),
              child: Center(
                child: SizedBox(
                  width: 112,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        g?.key ?? '总资产',
                        style: smallLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(g?.value ?? widget.total),
                          style: numberStyle.copyWith(fontSize: 19),
                        ),
                      ),
                      if (g != null && widget.total > 0)
                        Text(
                          '${share(g.value, widget.total)}',
                          style: smallLabel,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.amounts, this.total);
  final List<MapEntry<String, int>> amounts;
  final int total;
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.13;
    final circle = (Offset.zero & size).deflate(stroke / 2 + 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = paper;
    canvas.drawOval(circle, paint);
    if (total == 0) return;
    var angle = -math.pi / 2;
    for (final (i, g) in amounts.indexed) {
      if (g.value == 0) continue;
      final sweep = 2 * math.pi * g.value / total;
      canvas.drawArc(circle, angle, sweep, false, paint..color = _color(i));
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.amounts != amounts || old.total != total;
}
