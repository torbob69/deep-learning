import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/format.dart';
import '../theme.dart';
import 'charts.dart';
import 'common.dart';
import 'glass.dart';
import 'logo.dart';
import 'solar_icon.dart';

class Candle {
  const Candle(this.day, this.open, this.high, this.low, this.close, this.volume);

  factory Candle.from(dynamic row) {
    final close = (row['close'] as num).toDouble();
    double read(String key) => (row[key] as num?)?.toDouble() ?? close;
    return Candle(row['day'] as String, read('open'), read('high'), read('low'), close, (row['volume'] as num?) ?? 0);
  }

  final String day;
  final double open, high, low, close;
  final num volume;
}

/// Pita rentang yang menempel di ujung kanan harga. `low[k]` berlaku untuk lilin ke-`start + k`.
class Forecast {
  const Forecast(
      {required this.start, required this.low, required this.high, required this.p0, required this.level, required this.from_day});

  final int start;
  final List<double> low, high;
  final double p0;
  final double level;
  final String from_day;

  int get h => low.length - 1;
  int get end => start + h;
}

/// `ranges` berisi satu jawaban /range per horizon sampai yang dipilih; tepi di antaranya diinterpolasi.
Forecast? build_forecast(List<dynamic> ranges, List<Candle> candles) {
  final range = ranges.last as Map<String, dynamic>;
  final as_of = range['as_of_day'] as String;
  // pita berangkat dari close sebelum hari forecast (p0_day); server lama tidak mengirim tanggalnya
  final p0_day = range['p0_day'] as String?;
  final start = candles.lastIndexWhere(
      (candle) => p0_day == null ? candle.day.compareTo(as_of) < 0 : candle.day.compareTo(p0_day) <= 0);
  if (start < 0) return null;

  final p0 = (range['p0'] as num).toDouble();
  final low = [p0], high = [p0];
  var previous_h = 0;
  for (final row in ranges) {
    final h = row['h'] as int;
    final next_low = (row['low'] as num).toDouble(), next_high = (row['high'] as num).toDouble();
    final from_low = low.last, from_high = high.last;
    for (var day = previous_h + 1; day <= h; day++) {
      final ratio = (day - previous_h) / (h - previous_h);
      low.add(from_low + (next_low - from_low) * ratio);
      high.add(from_high + (next_high - from_high) * ratio);
    }
    previous_h = h;
  }
  return Forecast(
      start: start,
      low: low,
      high: high,
      p0: p0,
      level: (range['level'] as num).toDouble(),
      from_day: p0_day ?? candles[start].day);
}

List<double?> moving_average(List<double> values, int length) {
  final result = List<double?>.filled(values.length, null);
  var sum = 0.0;
  for (var i = 0; i < values.length; i++) {
    sum += values[i];
    if (i >= length) sum -= values[i - length];
    if (i >= length - 1) result[i] = sum / length;
  }
  return result;
}

/// Bagian sumbu waktu yang tampil, dalam satuan lilin. Lilin ke-i menempati [i, i + 1).
class ChartWindow {
  const ChartWindow(this.start, this.end);

  static const min_span = 5.0;

  final double start, end;
  double get span => end - start;

  /// Lebar dibatasi antara 5 lilin dan seluruh data, dan jendela tidak boleh keluar dari data.
  static ChartWindow clamped(double start, double span, int total) {
    final width = span.clamp(min<double>(min_span, total.toDouble()), total.toDouble());
    final from = start.clamp(0.0, total - width);
    return ChartWindow(from, from + width);
  }

  /// [days] lilin terakhir yang sudah terjadi, ditambah semua slot di depannya (pita rentang).
  static ChartWindow latest(int days, int candles, int total) {
    final first = max(candles - days, 0).toDouble();
    return clamped(first, total - first, total);
  }

  /// factor > 1 memperlebar jendela (zoom out). Titik di [anchor] (0..1) tetap di tempatnya.
  ChartWindow zoom(double factor, double anchor, int total) => pinch(anchor, anchor, 1 / factor, total);

  ChartWindow pan(double slots, int total) => clamped(start + slots, span, total);

  /// Cubit dan geser sekaligus: slot di bawah [from] pindah ke [to], lebar dibagi [scale].
  ChartWindow pinch(double from, double to, double scale, int total) {
    final width = (span / scale).clamp(min<double>(min_span, total.toDouble()), total.toDouble());
    return clamped(start + from * span - to * width, width, total);
  }

  static ChartWindow lerp(ChartWindow a, ChartWindow b, double t) =>
      ChartWindow(a.start + (b.start - a.start) * t, a.end + (b.end - a.end) * t);

  @override
  bool operator ==(Object other) => other is ChartWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'ChartWindow($start, $end)';
}

String compact(num value) {
  for (final (size, suffix) in [(1e9, 'B'), (1e6, 'M'), (1e3, 'K')]) {
    if (value >= size) return '${number(value / size, 1)}$suffix';
  }
  return number(value, 0);
}

// forecast berhenti di 63 hari bursa: rentang yang lebih panjang tetap menampilkan pita 3M
const range_days = {'1W': 5, '1M': 21, '3M': 63, '6M': 126, '1Y': 252, '5Y': 1260};

// hari kalender yang dimuat untuk grafik harian: 5Y ditambah ruang untuk MA 50
const price_history_days = 5 * 366 + 70;

/// Grafik harga: lilin + volume, crosshair, zoom (roda / cubit), geser, klik ganda untuk kembali.
class PriceChart extends StatefulWidget {
  const PriceChart(
      {super.key,
      required this.ticker,
      required this.candles,
      this.forecast,
      this.height = 420,
      this.on_intraday,
      this.initial_preset,
      this.on_preset});

  final String ticker;
  final List<Candle> candles;
  final Forecast? forecast;
  final double height;

  /// Kalau diisi, rentang "1D" muncul di barisnya dan membuka grafik 5 menit.
  final VoidCallback? on_intraday;
  final String? initial_preset;

  /// Dipanggil saat pengguna mengetuk salah satu rentang (1W ... 3M).
  final void Function(String preset)? on_preset;

  @override
  State<PriceChart> createState() => PriceChartState();
}

class PriceChartState extends State<PriceChart> with SingleTickerProviderStateMixin {
  static const axis_width = 64.0;
  static const axis_height = 24.0;

  late final glide = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);
  final focus = FocusNode();

  late var preset = widget.initial_preset ?? '3M';
  var custom = false;
  late ChartWindow target = preset_window();
  late ChartWindow origin = target;

  /// Lilin yang disorot, dan tinggi kursor (null kalau disorot lewat keyboard).
  int? cursor;
  double? cursor_y;
  var focused = false;
  // cincin fokus hanya untuk fokus dari keyboard, bukan setelah diklik
  var by_pointer = false;
  var dragging = false;
  final averages = <int>{};

  ChartWindow pinch_window = const ChartWindow(0, 1);
  double pinch_anchor = 0;
  double plot_width = 1;

  int get total => max(widget.candles.length, (widget.forecast?.end ?? 0) + 1);
  ChartWindow get window => ChartWindow.lerp(origin, target, Curves.easeOutQuart.transform(glide.value));

  ChartWindow preset_window() => ChartWindow.latest(range_days[preset]!, widget.candles.length, total);

  @override
  void didUpdateWidget(PriceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // horizon baru: kembali ke pilihan rentang supaya seluruh pita terlihat
    if (oldWidget.forecast?.h != widget.forecast?.h) custom = false;
    final next = custom ? ChartWindow.clamped(target.start, target.span, total) : preset_window();
    if (next != target) move_to(next);
    if (cursor != null && cursor! >= total) cursor = total - 1;
  }

  @override
  void dispose() {
    glide.dispose();
    focus.dispose();
    super.dispose();
  }

  void move_to(ChartWindow next, {bool animate = true}) {
    origin = window;
    target = next;
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      glide.forward(from: 0);
    } else {
      origin = next;
      glide.value = 1;
    }
  }

  void choose(String name) => setState(() {
        preset = name;
        custom = false;
        cursor = null;
        move_to(preset_window());
      });

  void adjust(ChartWindow next) => setState(() {
        custom = true;
        move_to(next, animate: false);
      });

  void point_at(Offset position) {
    final slot = (window.start + position.dx / plot_width * window.span).floor();
    setState(() {
      cursor = slot.clamp(0, total - 1);
      cursor_y = position.dy;
    });
  }

  void clear_cursor() => setState(() => cursor = cursor_y = null);

  /// Panah kiri/kanan: crosshair pindah satu hari, jendela ikut bergeser di tepinya.
  void step(int by) {
    final next = (cursor == null ? widget.candles.length - 1 : cursor! + by).clamp(0, total - 1);
    setState(() {
      cursor = next;
      cursor_y = null;
      final view = target;
      if (next < view.start || next + 1 > view.end) {
        custom = true;
        move_to(view.pan(next < view.start ? next - view.start : next + 1 - view.end, total), animate: false);
      }
    });
  }

  void take_focus() {
    by_pointer = true;
    focus.requestFocus();
  }

  KeyEventResult on_key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (by_pointer) setState(() => by_pointer = false);
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      step(-1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      step(1);
    } else if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add) {
      adjust(target.zoom(0.8, 0.5, total));
    } else if (key == LogicalKeyboardKey.minus) {
      adjust(target.zoom(1.25, 0.5, total));
    } else if (key == LogicalKeyboardKey.home) {
      choose(preset);
    } else if (key == LogicalKeyboardKey.escape && cursor != null) {
      clear_cursor();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void on_signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent && event is! PointerScaleEvent) return;
    // didaftarkan lebih dulu daripada halaman, jadi roda memperbesar grafik dan halaman tidak ikut bergulir
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      final anchor = (event.localPosition.dx / plot_width).clamp(0.0, 1.0);
      if (event is PointerScaleEvent) {
        adjust(target.zoom(1 / event.scale, anchor, total));
      } else if (event is PointerScrollEvent) {
        final delta = event.scrollDelta;
        adjust(delta.dx.abs() > delta.dy.abs()
            ? target.pan(delta.dx / plot_width * target.span, total)
            : target.zoom(exp(delta.dy * 0.0015), anchor, total));
      }
    });
  }

  /// Tanggal sebuah slot; slot di depan data dihitung dalam hari bursa sejak awal rentang.
  String slot_name(int index, {bool short = false}) {
    if (index < widget.candles.length) {
      return short ? short_date(widget.candles[index].day) : date_label(widget.candles[index].day);
    }
    final ahead = index - widget.forecast!.start;
    return short ? '+${ahead}d' : 'Trading day $ahead';
  }

  String? range_text(int index) {
    final forecast = widget.forecast;
    if (forecast == null) return null;
    final k = index - forecast.start;
    if (k <= 0 || k > forecast.h) return null;
    return 'Forecast for this day ${usd(forecast.low[k])} – ${usd(forecast.high[k])}';
  }

  /// Satu kalimat untuk pembaca layar dan legenda yang mengikuti kursor.
  String readout(int index) {
    final range = range_text(index);
    if (index >= widget.candles.length) return [slot_name(index), ?range].join(', ');
    final candle = widget.candles[index];
    final change = day_change(index);
    return [
      slot_name(index),
      'open ${usd(candle.open)}',
      'high ${usd(candle.high)}',
      'low ${usd(candle.low)}',
      'close ${usd(candle.close)}',
      if (change != null) '${change >= 0 ? 'up' : 'down'} ${percent(change.abs(), 2)}',
      'volume ${compact(candle.volume)}',
      ?range,
    ].join(', ');
  }

  double? day_change(int index) =>
      index > 0 ? widget.candles[index].close / widget.candles[index - 1].close - 1 : null;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = text.bodySmall!.copyWith(fontFeatures: tabular);
    if (widget.candles.isEmpty) return Text('No price data yet.', style: style);
    final closes = [for (final candle in widget.candles) candle.close];
    final lines = [for (final length in averages.toList()..sort()) (length, moving_average(closes, length))];
    final at = cursor ?? widget.candles.length - 1;
    final forecast = widget.forecast;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, children: [
        TabsEdge(
          child: Wrap(children: [
            if (widget.on_intraday != null) TextTab('1D', selected: false, on_tap: widget.on_intraday!),
            for (final name in range_days.keys)
              TextTab(name, selected: !custom && preset == name, on_tap: () {
                choose(name);
                widget.on_preset?.call(name);
              }),
          ]),
        ),
        Transform.translate(offset: const Offset(10, 0), child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (custom)
            Tooltip(
              message: 'Same as double-clicking the chart',
              child: TextButton(onPressed: () => choose(preset), child: const Text('Reset view')),
            ),
          for (final length in [20, 50])
            TextTab('MA $length',
                selected: averages.contains(length),
                on_tap: () => setState(() => averages.remove(length) ? null : averages.add(length))),
          GlassMenuButton(
            items: (close) => [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    'Scroll or pinch to zoom, drag to move, double-click to reset.\n'
                    'On touch, hold and slide to read a day. Keyboard: ← → read, + − zoom, Home reset.',
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: ink),
                  ),
                ),
              ),
            ],
            button: (context, toggle) => Tappable(
              on_tap: toggle,
              corner: 20,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: SolarIcon('info-circle', size: 18, color: muted, semanticLabel: 'Chart controls'),
              ),
            ),
          ),
        ])),
      ]),
      LayoutBuilder(builder: (context, constraints) {
        plot_width = max(constraints.maxWidth - axis_width, 1);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          // tinggi tetap, supaya grafik tidak melompat saat isi legenda berubah
          ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: MediaQuery.textScalerOf(context).scale(constraints.maxWidth >= 560 ? 38 : 57)),
            child: ExcludeSemantics(child: _legend(at, lines, style)),
          ),
          _plot(context, constraints.maxWidth, lines, style),
        ]);
      }),
      if (forecast != null)
        Row(spacing: 8, children: [
          Container(width: 14, height: 12, color: primary_strong.withValues(alpha: 0.28)),
          Expanded(
            child: Text(
                'Likely range (${(forecast.level * 100).round()}%), ${forecast.h} trading '
                '${forecast.h == 1 ? 'day' : 'days'} from ${short_date(forecast.from_day)}: '
                '${usd(forecast.low.last)} – ${usd(forecast.high.last)}',
                style: style),
          ),
        ]),
    ]);
  }

  Widget _legend(int at, List<(int, List<double?>)> lines, TextStyle style) {
    final bright = style.copyWith(color: ink);
    Widget pair(String label, String value, [Color color = ink]) => Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: style),
          TextSpan(text: value, style: style.copyWith(color: color)),
        ]));
    final children = <Widget>[Text(slot_name(at), style: bright.copyWith(fontWeight: FontWeight.w500))];
    if (at < widget.candles.length) {
      final candle = widget.candles[at];
      final change = day_change(at);
      final tone = candle.close >= candle.open ? gain_text : loss_text;
      children.addAll([
        pair('O', number(candle.open), tone),
        pair('H', number(candle.high), tone),
        pair('L', number(candle.low), tone),
        pair('C', number(candle.close), tone),
        if (change != null)
          Text('${change >= 0 ? '↑' : '↓'} ${percent(change.abs(), 2)}',
              style: style.copyWith(color: change >= 0 ? gain_text : loss_text)),
        pair('Vol', compact(candle.volume)),
        for (final (length, values) in lines)
          if (values[at] != null) pair('MA $length${length == 50 ? ' (dashed)' : ''}', number(values[at]!)),
      ]);
    }
    final range = range_text(at);
    if (range != null) children.add(Text(range, style: bright));
    return Wrap(spacing: 12, children: children);
  }

  Widget _plot(BuildContext context, double width, List<(int, List<double?>)> lines, TextStyle style) {
    final still = MediaQuery.disableAnimationsOf(context);
    final last = widget.candles.length - 1;
    return Semantics(
      container: true,
      label: '${widget.ticker} daily candlestick chart with volume, ${widget.candles.length} trading days. '
          'Latest: ${readout(last)}'
          '${widget.forecast == null ? '' : '. Likely range after ${widget.forecast!.h} trading days: '
              '${usd(widget.forecast!.low.last)} to ${usd(widget.forecast!.high.last)}'}',
      value: readout(cursor ?? last),
      increasedValue: readout(min((cursor ?? last) + 1, total - 1)),
      decreasedValue: readout(max((cursor ?? last) - 1, 0)),
      onIncrease: () => step(1),
      onDecrease: () => step(-1),
      child: Focus(
        focusNode: focus,
        onKeyEvent: on_key,
        onFocusChange: (value) => setState(() {
          focused = value;
          if (!value) by_pointer = false;
        }),
        child: SelectionContainer.disabled(
          child: Listener(
            onPointerSignal: on_signal,
            child: MouseRegion(
              cursor: dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.precise,
              onHover: (event) => point_at(event.localPosition),
              onExit: (_) => clear_cursor(),
              child: GestureDetector(
                excludeFromSemantics: true,
                onTapUp: (details) {
                  take_focus();
                  point_at(details.localPosition);
                },
                onDoubleTap: () => choose(preset),
                onLongPressStart: (details) => point_at(details.localPosition),
                onLongPressMoveUpdate: (details) => point_at(details.localPosition),
                onScaleStart: (details) {
                  take_focus();
                  pinch_window = window;
                  pinch_anchor = details.localFocalPoint.dx / plot_width;
                },
                onScaleUpdate: (details) {
                  dragging = true;
                  adjust(pinch_window.pinch(
                      pinch_anchor, details.localFocalPoint.dx / plot_width, details.scale, total));
                },
                onScaleEnd: (_) => setState(() => dragging = false),
                child: Container(
                  foregroundDecoration: focused && !by_pointer
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(radius), border: Border.all(color: primary_strong, width: 2))
                      : null,
                  child: RepaintBoundary(
                    // lilin muncul dari kiri ke kanan sekali saat halaman dibuka
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: still ? Duration.zero : const Duration(milliseconds: 900),
                      curve: Curves.easeOutQuart,
                      builder: (context, reveal, _) => AnimatedBuilder(
                        animation: glide,
                        builder: (context, _) => CustomPaint(
                          key: const ValueKey('price-plot'),
                          size: Size(width, widget.height),
                          painter: _PricePainter(
                              widget, window, lines, cursor, dragging ? null : cursor_y, style, reveal, slot_name),
                        ),
                      ),
                    ),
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

class _PricePainter extends CustomPainter {
  _PricePainter(
      this.chart, this.window, this.lines, this.cursor, this.cursor_y, this.style, this.reveal, this.slot_name);

  final PriceChart chart;
  final ChartWindow window;
  final List<(int, List<double?>)> lines;
  final int? cursor;
  final double? cursor_y;
  final TextStyle style;
  final double reveal;
  final String Function(int, {bool short}) slot_name;

  /// Teks dalam kotak kecil; [at] adalah titik tengah kiri (sumbu kanan) atau tengah atas (sumbu bawah).
  void tag(Canvas canvas, String value, Offset at, Color fill, Color color, {Size? center_in}) {
    final label = TextPainter(
        text: TextSpan(text: value, style: style.copyWith(color: color)), textDirection: TextDirection.ltr)
      ..layout();
    final width = label.width + 8, height = label.height + 2;
    final left = center_in == null ? at.dx : (at.dx - width / 2).clamp(0.0, max(0.0, center_in.width - width));
    final top = center_in == null ? at.dy - height / 2 : at.dy;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left.toDouble(), top, width, height), const Radius.circular(4)),
        Paint()..color = fill);
    label.paint(canvas, Offset(left + 4, top + 1));
    label.dispose();
  }

  void text_at(Canvas canvas, String value, Offset Function(Size) place) {
    final label = TextPainter(text: TextSpan(text: value, style: style), textDirection: TextDirection.ltr)..layout();
    label.paint(canvas, place(label.size));
    label.dispose();
  }

  void dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    final length = (to - from).distance;
    if (length == 0) return;
    final unit = (to - from) / length;
    for (var at = 0.0; at < length; at += 7) {
      canvas.drawLine(from + unit * at, from + unit * min(at + 4, length), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final candles = chart.candles;
    final forecast = chart.forecast;
    final width = max(size.width - PriceChartState.axis_width, 1.0);
    final bottom = size.height - PriceChartState.axis_height;
    final volume_height = bottom * 0.18;
    final price_bottom = bottom - volume_height - 8;
    final slot = width / window.span;
    double x(num i) => (i + 0.5 - window.start) * slot;
    final first = max(window.start.floor(), 0);
    final last = window.end.ceil() - 1;
    final last_candle = min(last, candles.length - 1);

    // sumbu harga menyesuaikan dengan yang sedang terlihat
    var low = double.infinity, high = double.negativeInfinity;
    var most_volume = 0.0;
    void include(double value) {
      low = min(low, value);
      high = max(high, value);
    }

    for (var i = first; i <= last_candle; i++) {
      include(candles[i].low);
      include(candles[i].high);
      most_volume = max(most_volume, candles[i].volume.toDouble());
      for (final (_, values) in lines) {
        if (values[i] != null) include(values[i]!);
      }
    }
    if (forecast != null) {
      for (var k = max(first - forecast.start, 0); k <= forecast.h && forecast.start + k <= last; k++) {
        include(forecast.low[k]);
        include(forecast.high[k]);
      }
    }
    if (!low.isFinite) return;
    final pad = high == low ? max(high.abs() * 0.05, 1e-6) : (high - low) * 0.06;
    low = max(0, low - pad);
    high += pad;
    double y(double value) => price_bottom - (value - low) / (high - low) * (price_bottom - 8);

    final grid = Paint()
      ..color = border.withValues(alpha: 0.7)
      ..strokeWidth = 0.7;
    final ticks = nice_ticks(low, high, price_bottom > 260 ? 6 : 4);
    final digits = ticks.every((value) => value == value.roundToDouble()) ? 0 : 2;
    for (final value in ticks) {
      canvas.drawLine(Offset(0, y(value)), Offset(width, y(value)), grid);
      text_at(canvas, number(value, digits), (label) => Offset(width + 8, y(value) - label.height / 2));
    }

    // label tanggal: jaraknya minimal 76px supaya tidak bertabrakan
    final every = max((76 / slot).ceil(), 1);
    for (var i = first; i <= last; i++) {
      if ((last - i) % every != 0 || x(i) < 22 || x(i) > width - 22) continue;
      text_at(canvas, slot_name(i, short: true), (label) => Offset(x(i) - label.width / 2, bottom + 4));
    }
    text_at(canvas, 'Vol ${compact(most_volume)}', (label) => Offset(width + 8, bottom - volume_height));

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, width * reveal, bottom));

    if (forecast != null) {
      final path = Path()..moveTo(x(forecast.start), y(forecast.high.first));
      for (var k = 1; k <= forecast.h; k++) {
        path.lineTo(x(forecast.start + k), y(forecast.high[k]));
      }
      for (var k = forecast.h; k >= 0; k--) {
        path.lineTo(x(forecast.start + k), y(forecast.low[k]));
      }
      path.close();
      canvas.drawPath(path, Paint()..color = primary_strong.withValues(alpha: 0.16));
      canvas.drawPath(
          path,
          Paint()
            ..color = primary_strong.withValues(alpha: 0.75)
            ..style = PaintingStyle.stroke);
    }

    final body = max(min(slot * 0.68, slot - 1), 1.0);
    for (var i = first; i <= last_candle; i++) {
      final candle = candles[i];
      // naik = badan berongga, turun = badan penuh: arahnya terbaca tanpa warna
      final up = candle.close >= candle.open;
      final color = up ? gain_text : loss_text;
      final paint = Paint()..color = color;
      final top = y(max(candle.open, candle.close)), base = y(min(candle.open, candle.close));
      final rect = Rect.fromLTRB(x(i) - body / 2, top, x(i) + body / 2, max(base, top + 1));
      canvas.drawLine(Offset(x(i), y(candle.high)), Offset(x(i), rect.top), paint);
      canvas.drawLine(Offset(x(i), rect.bottom), Offset(x(i), y(candle.low)), paint);
      if (up && body >= 4 && rect.height > 2) {
        canvas.drawRect(
            rect.deflate(0.6),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
      } else {
        canvas.drawRect(rect, Paint()..color = up ? gain : loss);
        canvas.drawRect(rect, paint..style = PaintingStyle.stroke);
      }
      if (most_volume > 0) {
        final tall = candle.volume / most_volume * volume_height;
        canvas.drawRect(Rect.fromLTRB(x(i) - body / 2, bottom - tall, x(i) + body / 2, bottom), Paint()..color = up ? gain : loss);
      }
    }

    for (final (length, values) in lines) {
      final paint = Paint()
        ..color = length == 20 ? primary_strong : ink.withValues(alpha: 0.8)
        ..strokeWidth = 1.4;
      for (var i = max(first, 1); i <= min(last_candle + 1, candles.length - 1); i++) {
        if (values[i - 1] == null) continue;
        final from = Offset(x(i - 1), y(values[i - 1]!)), to = Offset(x(i), y(values[i]!));
        // MA 50 putus-putus: dibedakan bukan hanya dari warnanya
        if (length == 50 && i.isOdd) continue;
        canvas.drawLine(from, to, paint);
      }
    }
    canvas.restore();

    // sumbu kanan: ujung pita, lalu harga terakhir di atasnya
    if (forecast != null && forecast.end <= last && forecast.end >= first) {
      for (final value in [forecast.high.last, forecast.low.last]) {
        tag(canvas, number(value), Offset(width + 2, y(value)), primary_soft, ink);
      }
    }
    final latest = candles.last;
    final previous = candles.length > 1 ? candles[candles.length - 2].close : latest.open;
    final tone = latest.close >= previous ? gain_text : loss_text;
    if (latest.close >= low && latest.close <= high) {
      dashed(canvas, Offset(0, y(latest.close)), Offset(width, y(latest.close)),
          Paint()..color = tone.withValues(alpha: 0.8));
      tag(canvas, number(latest.close), Offset(width + 2, y(latest.close)), tone, background);
    }

    final at = cursor;
    if (at == null || at < first || at > last) return;
    final cross = Paint()..color = muted;
    dashed(canvas, Offset(x(at), 0), Offset(x(at), bottom), cross);
    final line_y = cursor_y?.clamp(8.0, price_bottom) ?? (at < candles.length ? y(candles[at].close) : null);
    if (line_y != null) {
      dashed(canvas, Offset(0, line_y), Offset(width, line_y), cross);
      final price = low + (price_bottom - line_y) / (price_bottom - 8) * (high - low);
      tag(canvas, number(price), Offset(width + 2, line_y), surface_violet, ink);
    }
    tag(canvas, slot_name(at), Offset(x(at), bottom + 3), surface_violet, ink, center_in: size);
  }

  @override
  bool shouldRepaint(_PricePainter old) => true;
}
