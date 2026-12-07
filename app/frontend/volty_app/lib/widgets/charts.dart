import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class Series {
  const Series(this.name, this.values, this.color, {this.width = 2, this.split_zero = false});

  final String name;
  final List<double?> values;
  final Color color;
  final double width;

  /// Hijau di atas nol, merah di bawahnya (color diabaikan), dengan garis nol.
  final bool split_zero;
}

class Band {
  const Band(this.name, this.low, this.high, this.color);

  final String name;
  final List<double?> low;
  final List<double?> high;
  final Color color;
}

/// Grafik garis + pita (atau batang dari nol). Sentuh / arahkan kursor untuk membaca nilainya.
// ponytail: CustomPainter, bukan fl_chart; ganti kalau nanti butuh zoom atau banyak jenis grafik
class Chart extends StatefulWidget {
  const Chart({
    super.key,
    required this.x_labels,
    required this.format,
    required this.description,
    this.series = const [],
    this.bands = const [],
    this.bars,
    this.height = 220,
    this.bar_limit,
    this.quiet = false,
  });

  final List<String> x_labels;
  final String Function(double) format;
  final String description;
  final List<Series> series;
  final List<Band> bands;
  final List<double>? bars;
  final double height;

  /// Batas sumbu tetap (±) untuk grafik batang.
  final double? bar_limit;

  /// Nilai di bawah grafik hanya muncul saat disorot.
  final bool quiet;

  @override
  State<Chart> createState() => _ChartState();
}

class _ChartState extends State<Chart> {
  int? selected;

  String readout(int index) {
    final parts = <String>[widget.x_labels[index]];
    for (final series in widget.series) {
      final value = index < series.values.length ? series.values[index] : null;
      if (value != null) parts.add('${series.name} ${widget.format(value)}');
    }
    for (final band in widget.bands) {
      final low = band.low[index], high = band.high[index];
      if (low != null && high != null) parts.add('${band.name} ${widget.format(low)} – ${widget.format(high)}');
    }
    if (widget.bars != null) parts.add(widget.format(widget.bars![index]));
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: tabular);
    final count = widget.x_labels.length;
    if (count == 0) return Text('No data yet.', style: text);
    final index = selected == null ? null : min(selected!, count - 1);

    return Semantics(
      label: '${widget.description}. Latest: ${readout(count - 1)}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(builder: (context, constraints) {
          void pick(Offset position) {
            final ratio = ((position.dx - _ChartPainter.left) / (constraints.maxWidth - _ChartPainter.left)).clamp(0.0, 1.0);
            setState(() => selected = (ratio * (count - 1)).round());
          }

          return MouseRegion(
            onHover: (event) => pick(event.localPosition),
            onExit: (_) => setState(() => selected = null),
            child: GestureDetector(
              onTapDown: (details) => pick(details.localPosition),
              onHorizontalDragUpdate: (details) => pick(details.localPosition),
              child: TweenAnimationBuilder<double>(
                // garis digambar dari kiri ke kanan setiap kali datanya berganti
                key: ValueKey('${widget.x_labels.first}-${widget.x_labels.last}-$count'),
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
                curve: Curves.easeOutQuart,
                builder: (context, reveal, _) => CustomPaint(
                  size: Size(constraints.maxWidth, widget.height),
                  painter: _ChartPainter(widget, index, text, reveal),
                ),
              ),
            ),
          );
        }),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
              child: Padding(
                  padding: const EdgeInsets.only(left: _ChartPainter.left),
                  child: Text(widget.x_labels.first, style: text))),
          Flexible(child: Text(widget.x_labels.last, style: text, textAlign: TextAlign.right)),
        ]),
        const SizedBox(height: 4),
        ExcludeSemantics(
            child: Text(widget.quiet && index == null ? '' : readout(index ?? count - 1), style: text.copyWith(color: ink))),
        if (widget.series.length + widget.bands.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 16, runSpacing: 4, children: [
              for (final series in widget.series) _legend(series.name, series.color, 3, text),
              for (final band in widget.bands) _legend(band.name, band.color, 12, text),
            ]),
          ),
      ]),
    );
  }

  Widget _legend(String name, Color color, double height, TextStyle style) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: height, color: color),
        const SizedBox(width: 6),
        Text(name, style: style),
      ]);
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.chart, this.selected, this.style, this.reveal);

  static const left = 64.0;

  final Chart chart;
  final int? selected;
  final TextStyle style;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    final all = <double>[
      for (final series in chart.series) ...series.values.nonNulls,
      for (final band in chart.bands) ...[...band.low.nonNulls, ...band.high.nonNulls],
      ...?chart.bars,
    ];
    if (all.isEmpty) return;
    var low = all.reduce(min), high = all.reduce(max);
    if (chart.bars != null) {
      high = chart.bar_limit ?? max(high.abs(), low.abs());
      if (high == 0) high = 1;
      low = -high;
    } else {
      final pad = high == low ? max(high.abs() * 0.05, 1e-6) : (high - low) * 0.08;
      // nilai yang tidak pernah negatif (harga, volatilitas) tidak diberi sumbu negatif
      low = low >= 0 ? max(0.0, low - pad) : low - pad;
      high += pad;
    }

    final count = chart.x_labels.length;
    final width = size.width - left;
    final slot = width / (chart.bars != null ? count : max(count - 1, 1));
    double x(int i) => left + i * slot + (chart.bars != null ? slot / 2 : 0);
    double y(double value) => size.height - 8 - (value - low) / (high - low) * (size.height - 16);

    final grid = Paint()
      ..color = border
      ..strokeWidth = 0.7;
    // batang butuh garis nol, jadi jumlah garisnya genap
    final lines = chart.bars != null ? 2 : 3;
    for (var i = 0; i <= lines; i++) {
      final value = low + (high - low) * i / lines;
      canvas.drawLine(Offset(left, y(value)), Offset(size.width, y(value)), grid);
      final label = TextPainter(text: TextSpan(text: chart.format(value), style: style), textDirection: TextDirection.ltr)
        ..layout(maxWidth: left - 4);
      label.paint(canvas, Offset(0, y(value) - label.height / 2));
      label.dispose();
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, left + width * reveal + 2, size.height));

    for (final band in chart.bands) {
      final points = [for (var i = 0; i < count; i++) if (band.low[i] != null && band.high[i] != null) i];
      if (points.isEmpty) continue;
      final path = Path()..moveTo(x(points.first), y(band.high[points.first]!));
      for (final i in points) {
        path.lineTo(x(i), y(band.high[i]!));
      }
      for (final i in points.reversed) {
        path.lineTo(x(i), y(band.low[i]!));
      }
      path.close();
      canvas.drawPath(path, Paint()..color = band.color);
      canvas.drawPath(
          path,
          Paint()
            ..color = band.color.withValues(alpha: 0.75)
            ..style = PaintingStyle.stroke);
    }

    final bars = chart.bars;
    if (bars != null) {
      for (var i = 0; i < bars.length; i++) {
        final bar_width = max(slot * 0.7, 1.0);
        canvas.drawRect(Rect.fromPoints(Offset(x(i) - bar_width / 2, y(0)), Offset(x(i) + bar_width / 2, y(bars[i]))),
            Paint()..color = bars[i] >= 0 ? gain : loss);
      }
    }

    for (final series in chart.series) {
      final path = Path();
      var drawing = false;
      for (var i = 0; i < series.values.length; i++) {
        final value = series.values[i];
        if (value == null) {
          drawing = false;
          continue;
        }
        drawing ? path.lineTo(x(i), y(value)) : path.moveTo(x(i), y(value));
        drawing = true;
      }
      final stroke = Paint()
        ..color = series.color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = series.width;
      if (!series.split_zero) {
        canvas.drawPath(path, stroke);
        continue;
      }
      final zero = y(0);
      canvas.drawLine(Offset(left, zero), Offset(size.width, zero), Paint()..color = muted);
      for (final (clip, color) in [
        (Rect.fromLTRB(0, 0, size.width, zero), gain),
        (Rect.fromLTRB(0, zero, size.width, size.height), loss),
      ]) {
        canvas.save();
        canvas.clipRect(clip);
        canvas.drawPath(path, stroke..color = color);
        canvas.restore();
      }
    }

    canvas.restore();

    if (selected != null) {
      canvas.drawLine(Offset(x(selected!), 0), Offset(x(selected!), size.height), Paint()..color = muted);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.chart != chart || old.selected != selected || old.reveal != reveal;
}
