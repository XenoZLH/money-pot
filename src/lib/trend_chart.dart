import 'package:material_ui/material_ui.dart';
import 'dart:math' as math;
import 'balance.dart';
import 'chart_data.dart';
import 'ledger.dart';
import 'palette.dart';

class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.values,
    required this.period,
    required this.title,
    this.height = 185,
  });
  final ChartPeriod period;
  final String title;
  final double height;
  final List<Total> values;
  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? hovered;
  @override
  void didUpdateWidget(TrendChart old) {
    super.didUpdateWidget(old);
    if (old.period != widget.period || old.values != widget.values)
      hovered = null;
  }

  @override
  Widget build(BuildContext context) {
    final values = pointsForPeriod(widget.values, widget.period);
    final selected = hovered ?? values.length - 1;
    final start = DateTime.parse('${widget.period.start}T00:00:00Z');
    final span = DateTime.parse(
      '${widget.period.end}T00:00:00Z',
    ).difference(start).inDays;
    final xs = [
      for (final v in values)
        span == 0
            ? 0.5
            : DateTime.parse('${v.day}T00:00:00Z').difference(start).inDays /
                  span,
    ];
    final point = values.isEmpty ? null : values[selected];
    final readout = point == null
        ? ''
        : '${point.day == point.recordedDay ? '' : '沿用 '}${point.recordedDay}　${money(point.cents)}';
    const caption = smallLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 7,
          children: [
            Text(
              widget.title,
              style: TextStyle(color: ink, fontWeight: FontWeight.w600),
            ),
            if (point != null)
              Tooltip(
                message: point.day == point.recordedDay
                    ? '余额记录'
                    : '截至 ${point.day}，沿用 ${point.recordedDay} 的记录',
                child: Text(readout, style: caption),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            void select(double x) {
              if (xs.isEmpty) return;
              final fraction = (x - 5) / (box.maxWidth - 10);
              var nearest = 0;
              for (var i = 1; i < xs.length; i++) {
                if ((xs[i] - fraction).abs() < (xs[nearest] - fraction).abs())
                  nearest = i;
              }
              if (hovered != nearest) setState(() => hovered = nearest);
            }

            return Semantics(
              label: values.isEmpty ? '暂无趋势记录' : '${widget.title} $readout',
              child: MouseRegion(
                onHover: (e) => select(e.localPosition.dx),
                onExit: (_) => setState(() => hovered = null),
                child: GestureDetector(
                  onTapDown: (e) => select(e.localPosition.dx),
                  child: SizedBox(
                    height: widget.height,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _Plot(xs, values, selected),
                      child: values.isEmpty
                          ? const Center(
                              child: Text('此时段暂无余额记录', style: caption),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final day in {widget.period.start, widget.period.end})
              Text(day, style: caption),
          ],
        ),
      ],
    );
  }
}

class TrendSparkline extends StatefulWidget {
  const TrendSparkline({super.key, required this.history});
  final List<Total> history;
  @override
  State<TrendSparkline> createState() => _TrendSparklineState();
}

class _TrendSparklineState extends State<TrendSparkline> {
  int? hovered;
  @override
  Widget build(BuildContext context) {
    final series = widget.history;
    if (series.isEmpty)
      return const Center(child: Text('暂无走势', style: smallLabel));
    final values = [
      for (final r in series) (day: r.day, recordedDay: r.day, cents: r.cents),
    ];
    final span = savingDays(series.first.day, series.last.day);
    final xs = [
      for (final r in series)
        span == 0 ? 0.5 : savingDays(series.first.day, r.day) / span,
    ];
    final index = (hovered ?? series.length - 1).clamp(0, series.length - 1);
    final value = series[index];
    return LayoutBuilder(
      builder: (context, box) => MouseRegion(
        onHover: (e) {
          var nearest = 0;
          final x = (e.localPosition.dx - 5) / (box.maxWidth - 10);
          for (var i = 1; i < xs.length; i++) {
            if ((xs[i] - x).abs() < (xs[nearest] - x).abs()) nearest = i;
          }
          if (hovered != nearest) setState(() => hovered = nearest);
        },
        onExit: (_) => setState(() => hovered = null),
        child: Tooltip(
          message: '${value.day} · ${money(value.cents)}',
          child: CustomPaint(
            painter: _Plot(xs, values, index, compact: true),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _Plot extends CustomPainter {
  _Plot(this.xs, this.values, this.selected, {this.compact = false});
  final bool compact;
  final List<double> xs;
  final List<PlotValue> values;
  final int selected;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xffdfE7de)
      ..strokeWidth = 1;
    if (!compact)
      for (final fraction in [0.15, 0.5, 0.85]) {
        canvas.drawLine(
          Offset(0, size.height * fraction),
          Offset(size.width, size.height * fraction),
          grid,
        );
      }
    if (values.isEmpty) return;
    var lo = values.first.cents, hi = lo;
    for (final t in values) {
      if (t.cents < lo) lo = t.cents;
      if (t.cents > hi) hi = t.cents;
    }
    final points = [
      for (final (i, t) in values.indexed)
        Offset(
          5 + xs[i] * (size.width - 10),
          hi == lo
              ? size.height / 2
              : size.height -
                    10 -
                    (size.height - 20) * (t.cents - lo) / (hi - lo),
        ),
    ];
    final path = smoothTrendPath(points);
    final fill = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x5536785c), Color(0x0036785c)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xff36785c)
        ..strokeWidth = 2.8
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    final p = points[selected];
    canvas.drawCircle(p, 5, Paint()..color = const Color(0xffcde0d0));
    canvas.drawCircle(p, 2.5, Paint()..color = const Color(0xff285a46));
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.values != values || old.selected != selected;
}

// Cubic Hermite interpolation. Limit each shared tangent to both adjacent
// secants so segments stay between the recorded balances, even on uneven dates.
Path smoothTrendPath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  if (points.length == 1) return path;
  final slopes = <double>[];
  for (var i = 1; i < points.length; i++) {
    final diff = points[i] - points[i - 1];
    slopes.add(diff.dx == 0 ? 0 : diff.dy / diff.dx);
  }
  final tangents = [slopes.first];
  for (var i = 1; i < slopes.length; i++) {
    final left = slopes[i - 1], right = slopes[i];
    tangents.add(
      left * right <= 0 ? 0 : left.sign * math.min(left.abs(), right.abs()),
    );
  }
  tangents.add(slopes.last);
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i], dx = (b.dx - a.dx) / 3;
    path.cubicTo(
      a.dx + dx,
      a.dy + dx * tangents[i - 1],
      b.dx - dx,
      b.dy - dx * tangents[i],
      b.dx,
      b.dy,
    );
  }
  return path;
}
