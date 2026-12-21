import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'trade_bird.dart';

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

/// Garis kisi di kelipatan 1, 2, 2,5, atau 5 kali pangkat sepuluh; kira-kira [intervals] + 1 garis.
List<double> nice_ticks(double low, double high, [int intervals = 3]) {
  final rough = (high - low) / intervals;
  if (rough <= 0 || !rough.isFinite) return [low];
  final power = pow(10, (log(rough) / ln10).floor()).toDouble();
  final step = power * [1, 2, 2.5, 5, 10].firstWhere((m) => m * power >= rough);
  final first = (low / step).ceil();
  return [for (var i = first; i * step <= high + step * 1e-9; i++) i * step];
}

/// Grafik garis + pita (atau batang dari nol). Sentuh / arahkan kursor untuk membaca nilainya.
// ponytail: CustomPainter, bukan fl_chart; grafik harga dengan zoom ada di price_chart.dart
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
    this.glow = false,
    this.bird = false,
    this.delta,
    this.on_hover,
    this.on_tap,
    this.on_exit,
    this.held,
  });

  /// Indeks yang disorot dan posisi x-nya di grafik.
  final void Function(int index, double x)? on_hover;
  final void Function(int index, double x)? on_tap;
  final VoidCallback? on_exit;

  /// Indeks yang tetap disorot walau kursor sudah pergi (popup berita terbuka).
  final int? held;

  final List<String> x_labels;
  final String Function(double) format;
  final String description;
  final List<Series> series;
  final List<Band> bands;
  final List<double>? bars;
  final double height;

  /// Batas sumbu tetap (±) untuk grafik batang.
  final double? bar_limit;

  /// Gaya ringkas: isian tipis di bawah garis, tanpa kisi dan sumbu angka, nilai melayang saat disorot.
  final bool glow;

  /// Burung terbang mengikuti ujung garis pertama (hanya untuk satu garis tanpa pita atau batang).
  final bool bird;

  /// Teks selisih di balon burung yang mendarat, mis. 0,12%; tanpa ini balon menulis "since" lalu tanggal awal.
  final String Function(double first, double last)? delta;

  @override
  State<Chart> createState() => _ChartState();
}

class _ChartState extends State<Chart> with SingleTickerProviderStateMixin {
  int? selected;

  /// Detik berjalan untuk kepakan pelan burung yang hinggap; tanpa animasi sistem tidak ada Ticker.
  final clock = ValueNotifier<double>(0);
  late final Ticker ticker = createTicker((elapsed) => clock.value = elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run = widget.bird && !MediaQuery.disableAnimationsOf(context);
    if (run && !ticker.isActive) ticker.start();
    if (!run && ticker.isActive) ticker.stop();
  }

  @override
  void dispose() {
    ticker.dispose();
    clock.dispose();
    super.dispose();
  }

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
    return parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: tabular);
    final count = widget.x_labels.length;
    if (count == 0) return Text('No data yet.', style: text);
    final chosen = widget.held ?? selected;
    final index = chosen == null ? null : min(chosen, count - 1);

    return Semantics(
      label: '${widget.description}. Latest: ${readout(count - 1)}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(builder: (context, constraints) {
          // posisi x indeks, sama dengan yang dipakai painter
          final start = widget.glow ? 6.0 : _ChartPainter.left;
          final width = constraints.maxWidth - start - (widget.glow ? 10 : 0);
          final slot = width / (widget.bars != null ? count : max(count - 1, 1));
          final offset = widget.bars != null ? slot / 2 : 0.0;

          int pick(Offset position) {
            final at = ((position.dx - start - offset) / slot).round().clamp(0, count - 1);
            setState(() => selected = at);
            return at;
          }

          return MouseRegion(
            onHover: (event) {
              final at = pick(event.localPosition);
              widget.on_hover?.call(at, start + at * slot + offset);
            },
            onExit: (_) {
              setState(() => selected = null);
              widget.on_exit?.call();
            },
            child: GestureDetector(
              onTapDown: (details) => pick(details.localPosition),
              onTapUp: widget.on_tap == null
                  ? null
                  : (details) {
                      final at = pick(details.localPosition);
                      widget.on_tap!(at, start + at * slot + offset);
                    },
              onHorizontalDragUpdate: (details) => pick(details.localPosition),
              child: TweenAnimationBuilder<double>(
                // garis digambar dari kiri ke kanan setiap kali datanya berganti
                key: ValueKey('${widget.x_labels.first}-${widget.x_labels.last}-$count'),
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : Duration(milliseconds: _ChartPainter.flight_ms(widget.bird)),
                // waktu linear dipakai kepakan sayap; garis dan burung memakai versi yang melambat di ujung
                builder: (context, time, _) => CustomPaint(
                  size: Size(constraints.maxWidth, widget.height),
                  painter: _ChartPainter(widget, index, text, Curves.easeOutQuart.transform(time), time, widget.bird ? clock : null),
                ),
              ),
            ),
          );
        }),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
              child: Padding(
                  padding: EdgeInsets.only(left: widget.glow ? 0 : _ChartPainter.left),
                  child: Text(widget.x_labels.first, style: text))),
          Flexible(child: Text(widget.x_labels.last, style: text, textAlign: TextAlign.right)),
        ]),
        if (!widget.glow)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 20),
              child: index != null
                  ? ExcludeSemantics(child: Text(readout(index), style: text.copyWith(color: ink)))
                  : widget.series.length + widget.bands.length > 1
                      ? Wrap(spacing: 16, runSpacing: 4, children: [
                          for (final series in widget.series) _legend(series.name, series.color, 3, text),
                          for (final band in widget.bands) _legend(band.name, band.color, 12, text),
                        ])
                      : null,
            ),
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
  _ChartPainter(this.chart, this.selected, this.style, this.reveal, this.time, this.clock) : super(repaint: clock);

  /// Detik berjalan; hanya untuk grafik berburung (kepakan pelan setelah mendarat).
  final ValueNotifier<double>? clock;

  static const left = 64.0;

  static int flight_ms(bool bird) => bird ? 2200 : 900;

  /// Garis dengan cahaya lembut dan pangkal yang memudar, dipakai grafik berburung.
  void paint_bird_line(Canvas canvas, Path line, Color color, double from, double to, double width) {
    canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
              Offset(from, 0), Offset(to, 0), [color.withValues(alpha: 0.15), color, color], [0, 0.7, 1]));
  }

  /// Isian tipis ke arah garis dasar, garisnya sendiri, titik ujung, dan label sorotan.
  void paint_glow(Canvas canvas, Size size, double Function(int) x, double Function(double) y, double low, double high) {
    final series = chart.series.first;
    final values = series.values;
    final points = [for (var i = 0; i < values.length; i++) if (values[i] != null) i];
    if (points.isEmpty) return;
    final line = Path()..moveTo(x(points.first), y(values[points.first]!));
    for (final i in points.skip(1)) {
      line.lineTo(x(i), y(values[i]!));
    }

    // garis dasar: nol (awal periode, atau netral); isian jatuh ke sana
    final base = low <= 0 && high >= 0 ? y(0) : size.height;
    final area = Path.from(line)
      ..lineTo(x(points.last), base)
      ..lineTo(x(points.first), base)
      ..close();
    final dashes = Paint()..color = muted.withValues(alpha: 0.45);
    for (var start = 0.0; start < size.width; start += 8) {
      canvas.drawLine(Offset(start, base), Offset(min(start + 4, size.width), base), dashes);
    }

    final halves = series.split_zero
        ? [(Rect.fromLTRB(-8, -8, size.width + 8, base), gain_text), (Rect.fromLTRB(-8, base, size.width + 8, size.height + 8), loss_text)]
        : [(Rect.fromLTRB(-8, -8, size.width + 8, size.height + 8), series.color)];
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(-8, -8, (size.width + 16) * reveal, size.height + 16));
    for (final (clip, color) in halves) {
      canvas.save();
      canvas.clipRect(clip);
      // pekat di tepi atas dan bawah, hilang di garis dasar, di sisi mana pun garisnya berada
      final fade = color.withValues(alpha: 0.02);
      final solid = color.withValues(alpha: 0.18);
      canvas.drawPath(
          area,
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, Offset(0, size.height), [solid, fade, solid], [0, (base / size.height).clamp(0.0, 1.0), 1]));
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      if (chart.bird) {
        paint_bird_line(canvas, line, color, x(points.first), x(points.last), 2.2);
      } else {
        canvas.drawPath(line, stroke..strokeWidth = 2);
      }
      canvas.restore();
    }
    canvas.restore();
    if (chart.bird) paint_flyer(canvas, size, x, y);

    final at = selected != null && values[selected!] != null ? selected! : points.last;
    if (reveal < 1 && selected == null) return;
    final value = values[at]!;
    final color = series.split_zero ? (value >= 0 ? gain_text : loss_text) : series.color;
    final dot = Offset(x(at), y(value));
    canvas.drawCircle(dot, 3.5, Paint()..color = color);

    if (selected == null) return;
    canvas.drawLine(Offset(dot.dx, 0), Offset(dot.dx, size.height), Paint()..color = ink.withValues(alpha: 0.25));
    final label = TextPainter(
        text: TextSpan(text: '${chart.x_labels[at]}  ${chart.format(value)}', style: style.copyWith(color: ink)),
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: size.width);
    final box_width = label.width + 16;
    final left_edge = (dot.dx - box_width / 2).clamp(0.0, max(0.0, size.width - box_width)).toDouble();
    // label pindah ke bawah kalau titiknya di dekat tepi atas
    final top = dot.dy < label.height + 22 ? dot.dy + 12 : dot.dy - label.height - 20;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(left_edge, top, box_width, label.height + 8), const Radius.circular(6));
    canvas.drawRRect(box, Paint()..color = surface_violet);
    canvas.drawRRect(
        box,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke);
    label.paint(canvas, Offset(left_edge + 8, top + 4));
    label.dispose();
  }

  /// Burung terbang di ujung garis yang sedang digambar, miring mengikuti kemiringan garisnya.
  void paint_flyer(Canvas canvas, Size size, double Function(int) x, double Function(double) y) {
    final values = chart.series.first.values;
    final last = values.length - 1;
    double? value_at(double position) {
      final index = position.floor().clamp(0, last);
      final next = min(index + 1, last);
      final a = values[index], b = values[next];
      if (a == null || b == null) return null;
      return a + (b - a) * (position - index);
    }

    final head = last * reveal;
    final reach = max(1.0, last * 0.05);
    final from = max(0.0, head - reach), to = min(last.toDouble(), head + reach);
    final here = value_at(head), behind = value_at(from), ahead = value_at(to);
    if (here == null || behind == null || ahead == null || to == from) return;

    final run = x(1) - x(0);
    final slope = atan2(y(ahead) - y(behind), (to - from) * run);
    final tilt = (slope * 180 / pi).clamp(-40.0, 40.0);

    // mendarat: setelah 88% garis, burung meluruskan badan, sayap berhenti, balon nilai muncul
    final landing = reveal > 0.88 ? (reveal - 0.88) / 0.12 : 0.0;
    final landed = 1 - pow(1 - landing, 3).toDouble();
    // terbang: kepakan cepat dan lebar; hinggap: kepakan pelan dan kecil yang tidak pernah berhenti
    final flight_flap = wing_flap_degrees(time * _ChartPainter.flight_ms(true), period: 140) * 1.4 * (1 - landed);
    final perch_flap = wing_flap_degrees((clock?.value ?? 0) * 1000, period: 520) * 0.75 * landed;
    final pose = BirdPose(tilt_degrees: tilt * (1 - landed), flap_degrees: flight_flap + perch_flap);

    final head_x = x(0) + (x(last) - x(0)) * reveal;
    final head_y = y(here);
    final fly = 1 - landed;

    if (fly > 0 && reveal < 1) {
      for (final (dx, dy, length, alpha) in [(-26.0, -3.0, 30.0, 0.5), (-34.0, 6.0, 40.0, 0.32), (-24.0, 13.0, 26.0, 0.2)]) {
        canvas.drawLine(
            Offset(head_x + dx - length, head_y + dy - 6),
            Offset(head_x + dx, head_y + dy - 6),
            Paint()
              ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * fly)
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round);
      }
    }

    const scale = 0.55;
    canvas.save();
    canvas.translate(head_x - 12 + 4 * landed, head_y - 9 - landed);
    canvas.scale(scale);
    paint_bird(canvas, Offset(-bird_width / 2, -bird_height / 2), pose);
    canvas.restore();

    // label nilai yang ikut terbang
    if (fly > 0.01) {
      _bubble(canvas, size, [(chart.format(here), ink, true)],
          left: (head_x - 14).clamp(2.0, size.width), top: max(0.0, head_y - 44), alpha: fly, center: true);
    }

    // setelah mendarat: garis jatuh ke dasar dan balon berisi nilai akhir dan selisihnya
    if (landed > 0 && selected == null) {
      final first = values.firstWhere((v) => v != null)!, final_value = values[last]!;
      final up = final_value >= first;
      final tone = up ? gain_text : loss_text;
      final bottom = size.height - 8;
      final dash = Paint()..color = tone.withValues(alpha: 0.7 * landed);
      for (var at = head_y + 6; at < bottom; at += 7) {
        canvas.drawLine(Offset(x(last), at), Offset(x(last), min(at + 3, bottom)), dash);
      }
      final sub = chart.delta?.call(first, final_value) ?? 'since ${chart.x_labels.first}';
      _bubble(canvas, size, [(chart.format(final_value), ink, true), ('${up ? '▲' : '▼'} $sub', tone, false)],
          left: x(last) - 14, top: max(0.0, head_y - 58), alpha: landed, align_right: true);
    }
  }

  /// Balon kecil dengan satu atau dua baris teks; [left] adalah tepi kiri, atau tepi kanan kalau [align_right].
  void _bubble(Canvas canvas, Size size, List<(String, Color, bool)> lines,
      {required double left, required double top, required double alpha, bool center = false, bool align_right = false}) {
    final painters = [
      for (final (text, color, bold) in lines)
        TextPainter(
            text: TextSpan(
                text: text,
                style: style.copyWith(color: color.withValues(alpha: alpha), fontWeight: bold ? FontWeight.w600 : null)),
            textDirection: TextDirection.ltr)
          ..layout(maxWidth: size.width)
    ];
    final inner = painters.map((p) => p.width).reduce(max);
    final box_width = inner + 16;
    final box_height = painters.fold<double>(8, (sum, p) => sum + p.height);
    var edge = center ? left - box_width / 2 : (align_right ? left - box_width : left);
    edge = edge.clamp(0.0, max(0.0, size.width - box_width)).toDouble();
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(edge, top, box_width, box_height), const Radius.circular(8));
    canvas.drawRRect(box, Paint()..color = surface_violet.withValues(alpha: alpha));
    canvas.drawRRect(
        box,
        Paint()
          ..color = border.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke);
    var row = top + 4;
    for (final painter in painters) {
      painter.paint(canvas, Offset(edge + 8, row));
      row += painter.height;
      painter.dispose();
    }
  }

  final Chart chart;
  final int? selected;
  final TextStyle style;
  final double reveal;

  /// Waktu animasi linear 0..1 (reveal sudah dilunakkan di ujung).
  final double time;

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
    // gaya ringkas tidak punya sumbu angka; sisakan ruang untuk titik ujung
    final start = chart.glow ? 6.0 : left;
    final width = size.width - start - (chart.glow ? 10 : 0);
    final slot = width / (chart.bars != null ? count : max(count - 1, 1));
    double x(int i) => start + i * slot + (chart.bars != null ? slot / 2 : 0);
    double y(double value) => size.height - 8 - (value - low) / (high - low) * (size.height - 16);

    if (chart.glow) {
      paint_glow(canvas, size, x, y, low, high);
      return;
    }

    final grid = Paint()
      ..color = border
      ..strokeWidth = 0.7;
    // batang butuh garis nol; selain itu garis jatuh di angka bulat, bukan di tepi data
    final ticks = chart.bars != null ? [low, 0.0, high] : nice_ticks(low, high);
    for (final value in ticks) {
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
        if (chart.bird && series == chart.series.first && series.values.every((v) => v != null)) {
          final bottom = size.height - 8;
          final area = Path.from(path)
            ..lineTo(x(count - 1), bottom)
            ..lineTo(x(0), bottom)
            ..close();
          canvas.drawPath(
              area,
              Paint()
                ..shader = ui.Gradient.linear(
                    Offset.zero, Offset(0, size.height), [series.color.withValues(alpha: 0.22), series.color.withValues(alpha: 0)]));
          paint_bird_line(canvas, path, series.color, x(0), x(count - 1), 2.2);
        } else {
          canvas.drawPath(path, stroke);
        }
        continue;
      }
      final zero = y(0);
      canvas.drawLine(Offset(left, zero), Offset(size.width, zero), Paint()..color = muted);
      for (final (clip, color) in [
        (Rect.fromLTRB(0, 0, size.width, zero), gain_text),
        (Rect.fromLTRB(0, zero, size.width, size.height), loss_text),
      ]) {
        canvas.save();
        canvas.clipRect(clip);
        canvas.drawPath(path, stroke..color = color);
        canvas.restore();
      }
    }

    canvas.restore();
    if (chart.bird && chart.bars == null) paint_flyer(canvas, size, x, y);

    if (selected != null) {
      canvas.drawLine(Offset(x(selected!), 0), Offset(x(selected!), size.height), Paint()..color = muted);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.chart != chart || old.selected != selected || old.reveal != reveal || old.time != time;
}
