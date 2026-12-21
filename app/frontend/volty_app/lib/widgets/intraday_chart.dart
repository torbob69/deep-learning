import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'charts.dart';
import 'common.dart';
import 'price_chart.dart' show compact, range_days;
import 'skeleton.dart';

/// Satu bar 5 menit IEX. [ts] adalah awal bar (UTC).
class Bar {
  const Bar(this.ts, this.open, this.high, this.low, this.close, this.volume);

  factory Bar.from(Map<String, dynamic> row) => Bar(
        DateTime.parse(row['ts'] as String).toUtc(),
        (row['open'] as num).toDouble(),
        (row['high'] as num).toDouble(),
        (row['low'] as num).toDouble(),
        (row['close'] as num).toDouble(),
        (row['volume'] as num?) ?? 0,
      );

  final DateTime ts;
  final double open, high, low, close;
  final num volume;
}

const session_slots = 78; // 09:30-16:00 dalam bar 5 menit

/// Batas rentang hari ini: [level] 0,8 dan 0,95, dari close kemarin.
class DayRange {
  const DayRange(this.level, this.low, this.high);

  final double level, low, high;
}

/// Bar dari satu sesi (hari New York terbaru), terurut. Bar dengan `ts` sama hanya muncul sekali.
List<Bar> latest_session(Iterable<Bar> bars) {
  final all = bars.toList();
  if (all.isEmpty) return [];
  final newest = all.map((bar) => bar.ts).reduce((a, b) => a.isAfter(b) ? a : b);
  final day = ny_day(newest);
  return all.where((bar) => ny_day(bar.ts) == day).toList()..sort((a, b) => a.ts.compareTo(b.ts));
}

/// Tab 1D: candle 5 menit live (IEX) dengan rentang h = 1 sebagai pita di sekitar close kemarin.
class IntradayChart extends StatefulWidget {
  const IntradayChart({super.key, required this.ticker, required this.ranges, required this.on_daily, this.height = 420, this.poll});

  final String ticker;

  /// Jawaban /range h=1 untuk level 0,8 dan 0,95 (urutan itu).
  final Future<List<dynamic>> ranges;
  final void Function(String preset) on_daily;
  final double height;

  /// Saham di luar 50 inti tidak punya event harga; grafiknya diambil ulang dengan jeda ini.
  final Duration? poll;

  @override
  State<IntradayChart> createState() => _IntradayChartState();
}

class _IntradayChartState extends State<IntradayChart> {
  static const axis_width = 64.0;
  static const axis_height = 24.0;

  final bars = <int, Bar>{};
  final waiting = <Bar>[];
  StreamSubscription<dynamic>? subscription;
  Timer? poller;
  var loaded = false;
  Object? error;
  var seen_connections = 0;
  var show_range = true;
  int? cursor;
  List<DayRange> day_ranges = const [];
  double? prev_close;
  String? prev_close_day;

  String get path => '/stocks/${Uri.encodeComponent(widget.ticker)}/intraday';

  @override
  void initState() {
    super.initState();
    // urutan: berlangganan dulu, lalu REST, lalu event yang menunggu; `ts` yang sama ditimpa
    subscription = Api.events(['price']).listen(on_event);
    Api.connections.addListener(on_connected);
    read_ranges();
    start();
    if (widget.poll != null) poller = Timer.periodic(widget.poll!, (_) => fill());
  }

  @override
  void didUpdateWidget(IntradayChart old) {
    super.didUpdateWidget(old);
    if (old.ranges != widget.ranges) read_ranges();
  }

  @override
  void dispose() {
    subscription?.cancel();
    poller?.cancel();
    Api.connections.removeListener(on_connected);
    super.dispose();
  }

  Future<void> start() async {
    await Api.when_ready();
    seen_connections = Api.connections.value;
    await fill();
  }

  /// Sesudah koneksi tersambung ulang, event yang terlewat tidak diulang server: isi lewat REST.
  void on_connected() {
    if (Api.connections.value == seen_connections) return;
    seen_connections = Api.connections.value;
    fill();
  }

  Future<void> fill() async {
    // event yang datang selama pengambilan ditahan, supaya tidak ditimpa jawaban REST yang lebih lama
    loaded = false;
    List<Bar> fetched = const [];
    Object? failure;
    try {
      final data = await Api.get(path) as Map<String, dynamic>;
      fetched = [for (final row in data['bars'] as List) Bar.from(row as Map<String, dynamic>)];
    } catch (e) {
      failure = e;
    }
    if (!mounted) return;
    setState(() {
      for (final bar in fetched) {
        bars[bar.ts.millisecondsSinceEpoch] = bar;
      }
      for (final bar in waiting) {
        bars[bar.ts.millisecondsSinceEpoch] = bar;
      }
      waiting.clear();
      loaded = true;
      error = bars.isEmpty ? failure : null;
    });
  }

  void on_event(Map<String, dynamic> event) {
    if (event['type'] != 'price.updated') return;
    for (final row in (event['data'] as Map)['bars'] as List) {
      final map = row as Map<String, dynamic>;
      if (map['ticker'] != widget.ticker) continue;
      final bar = Bar.from(map);
      if (!loaded) {
        waiting.add(bar);
      } else if (mounted) {
        setState(() => bars[bar.ts.millisecondsSinceEpoch] = bar);
      }
    }
  }

  Future<void> read_ranges() async {
    try {
      final answers = await widget.ranges;
      if (!mounted) return;
      setState(() {
        day_ranges = [
          for (final answer in answers)
            DayRange((answer['level'] as num).toDouble(), (answer['low'] as num).toDouble(), (answer['high'] as num).toDouble()),
        ];
        prev_close = (answers.first['p0'] as num).toDouble();
        prev_close_day = answers.first['p0_day'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => day_ranges = const []);
    }
  }

  int slot_of(Bar bar) => bar.ts.difference(ny_session_open(bar.ts)).inMinutes ~/ 5;

  void point_at(Offset position, double plot_width, List<Bar> shown) {
    final slot = (position.dx / plot_width * session_slots).floor();
    final index = shown.indexWhere((bar) => slot_of(bar) == slot);
    setState(() => cursor = index < 0 ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = text.bodySmall!.copyWith(fontFeatures: tabular);
    final shown = latest_session(bars.values);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, children: [
        Wrap(children: [
          const TextTab('1D', selected: true, on_tap: _nothing),
          for (final name in range_days.keys) TextTab(name, selected: false, on_tap: () => widget.on_daily(name)),
        ]),
        TextTab('Likely range', selected: show_range, on_tap: () => setState(() => show_range = !show_range)),
      ]),
      if (!loaded && shown.isEmpty)
        Skeleton.block(widget.height)
      else if (error != null)
        ErrorBox(error!, on_retry: fill)
      else if (shown.isEmpty)
        Text('No 5-minute prices yet. They appear while the market is open.', style: style)
      else ...[
        LayoutBuilder(builder: (context, constraints) {
          final plot_width = max(constraints.maxWidth - axis_width, 1.0);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(constraints.maxWidth >= 560 ? 38 : 57)),
              child: ExcludeSemantics(child: _legend(shown, style)),
            ),
            Semantics(
              container: true,
              label: '${widget.ticker} 5-minute candlestick chart, ${shown.length} bars from IEX. ${_readout(shown.last)}',
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (event) => point_at(event.localPosition, plot_width, shown),
                onExit: (_) => setState(() => cursor = null),
                child: GestureDetector(
                  excludeFromSemantics: true,
                  onTapUp: (details) => point_at(details.localPosition, plot_width, shown),
                  onLongPressStart: (details) => point_at(details.localPosition, plot_width, shown),
                  onLongPressMoveUpdate: (details) => point_at(details.localPosition, plot_width, shown),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const ValueKey('intraday-plot'),
                      size: Size(constraints.maxWidth, widget.height),
                      painter: _IntradayPainter(shown, show_range ? day_ranges : const [], prev_close, cursor, style, slot_of),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        }),
        Text(_footer(shown), style: style),
        if (day_ranges.isNotEmpty)
          Row(spacing: 8, children: [
            Container(width: 14, height: 12, color: primary_strong.withValues(alpha: 0.28)),
            Expanded(child: Text(_range_text(shown), style: style)),
          ]),
      ],
    ]);
  }

  String _readout(Bar bar) =>
      '${ny_clock(bar.ts)} New York, open ${usd(bar.open)}, high ${usd(bar.high)}, low ${usd(bar.low)}, close ${usd(bar.close)}, '
      'volume ${compact(bar.volume)}';

  Widget _legend(List<Bar> shown, TextStyle style) {
    final bright = style.copyWith(color: ink);
    Widget pair(String label, String value, [Color color = ink]) => Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: style),
          TextSpan(text: value, style: style.copyWith(color: color)),
        ]));
    final at = cursor != null && cursor! < shown.length ? shown[cursor!] : null;
    if (at != null) {
      final tone = at.close >= at.open ? gain_text : loss_text;
      return Wrap(spacing: 12, children: [
        Text('${short_date(ny_day(at.ts))}, ${ny_clock(at.ts)} NY', style: bright.copyWith(fontWeight: FontWeight.w500)),
        pair('O', number(at.open), tone),
        pair('H', number(at.high), tone),
        pair('L', number(at.low), tone),
        pair('C', number(at.close), tone),
        pair('Vol', compact(at.volume)),
      ]);
    }
    final first = shown.first, last = shown.last;
    final high = shown.map((bar) => bar.high).reduce(max), low = shown.map((bar) => bar.low).reduce(min);
    final tone = last.close >= first.open ? gain_text : loss_text;
    return Wrap(spacing: 12, children: [
      Text('${short_date(ny_day(last.ts))} so far (provisional)', style: bright.copyWith(fontWeight: FontWeight.w500)),
      pair('O', number(first.open), tone),
      pair('H', number(high), tone),
      pair('L', number(low), tone),
      pair('C', number(last.close), tone),
    ]);
  }

  String _footer(List<Bar> shown) {
    final today = ny_day(DateTime.now().toUtc());
    final day = ny_day(shown.last.ts);
    final closed = day == today ? '' : ' Showing the last session, ${date_label(day)}.';
    return 'IEX 5-minute bars, last bar from ${ny_clock(shown.last.ts)} New York.$closed '
        'IEX volume is a small share of the whole market, so highs and lows can differ slightly from the consolidated tape.';
  }

  String _range_text(List<Bar> shown) {
    String pair(DayRange range) => '${(range.level * 100).round()}% ${usd(range.low)} – ${usd(range.high)}';
    return 'Likely range for the day: ${day_ranges.map(pair).join(', ')}, measured from the previous close'
        '${prev_close == null ? '' : ' (${usd(prev_close!)}${prev_close_day == null ? '' : ', ${short_date(prev_close_day)}'})'}.';
  }
}

void _nothing() {}

class _IntradayPainter extends CustomPainter {
  _IntradayPainter(this.bars, this.ranges, this.prev_close, this.cursor, this.style, this.slot_of);

  final List<Bar> bars;
  final List<DayRange> ranges;
  final double? prev_close;
  final int? cursor;
  final TextStyle style;
  final int Function(Bar) slot_of;

  void text_at(Canvas canvas, String value, Offset Function(Size) place, [Color? color]) {
    final label = TextPainter(
        text: TextSpan(text: value, style: color == null ? style : style.copyWith(color: color)), textDirection: TextDirection.ltr)
      ..layout();
    label.paint(canvas, place(label.size));
    label.dispose();
  }

  void tag(Canvas canvas, String value, Offset at, Color fill, Color color) {
    final label =
        TextPainter(text: TextSpan(text: value, style: style.copyWith(color: color)), textDirection: TextDirection.ltr)..layout();
    final rect = Rect.fromLTWH(at.dx, at.dy - (label.height + 2) / 2, label.width + 8, label.height + 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = fill);
    label.paint(canvas, Offset(rect.left + 4, rect.top + 1));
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
    final width = max(size.width - _IntradayChartState.axis_width, 1.0);
    final bottom = size.height - _IntradayChartState.axis_height;
    final volume_height = bottom * 0.18;
    final price_bottom = bottom - volume_height - 8;
    final slot = width / session_slots;
    double x(int index) => (index + 0.5) * slot;

    var low = bars.map((bar) => bar.low).reduce(min), high = bars.map((bar) => bar.high).reduce(max);
    for (final range in ranges) {
      low = min(low, range.low);
      high = max(high, range.high);
    }
    if (prev_close != null && ranges.isNotEmpty) {
      low = min(low, prev_close!);
      high = max(high, prev_close!);
    }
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
    for (var hour = 10; hour <= 15; hour++) {
      final index = (hour * 60 - (9 * 60 + 30)) ~/ 5;
      text_at(canvas, '$hour:00', (label) => Offset(x(index) - label.width / 2, bottom + 4));
    }

    // pita rentang: 95% lebih pucat di luar, 80% lebih pekat di dalam
    for (final (order, range) in (List.of(ranges)..sort((a, b) => b.level.compareTo(a.level))).indexed) {
      final top = y(range.high), base = y(range.low);
      canvas.drawRect(Rect.fromLTRB(0, top, width, base), Paint()..color = primary_strong.withValues(alpha: order == 0 ? 0.07 : 0.14));
      final edge = Paint()..color = primary_strong.withValues(alpha: 0.7);
      canvas.drawLine(Offset(0, top), Offset(width, top), edge);
      canvas.drawLine(Offset(0, base), Offset(width, base), edge);
      tag(canvas, number(range.high), Offset(width + 2, top), primary_soft, ink);
      tag(canvas, number(range.low), Offset(width + 2, base), primary_soft, ink);
    }
    if (prev_close != null && ranges.isNotEmpty) {
      dashed(canvas, Offset(0, y(prev_close!)), Offset(width, y(prev_close!)), Paint()..color = muted);
      text_at(canvas, 'Previous close ${number(prev_close!)}', (label) => Offset(6, y(prev_close!) - label.height - 2), muted);
    }

    var most_volume = 0.0;
    for (final bar in bars) {
      most_volume = max(most_volume, bar.volume.toDouble());
    }
    text_at(canvas, 'Vol ${compact(most_volume)}', (label) => Offset(width + 8, bottom - volume_height));

    final body = max(min(slot * 0.68, slot - 1), 1.0);
    for (final bar in bars) {
      final index = slot_of(bar);
      if (index < 0 || index >= session_slots) continue;
      final up = bar.close >= bar.open;
      final color = up ? gain_text : loss_text;
      final paint = Paint()..color = color;
      final top = y(max(bar.open, bar.close)), base = y(min(bar.open, bar.close));
      final rect = Rect.fromLTRB(x(index) - body / 2, top, x(index) + body / 2, max(base, top + 1));
      canvas.drawLine(Offset(x(index), y(bar.high)), Offset(x(index), rect.top), paint);
      canvas.drawLine(Offset(x(index), rect.bottom), Offset(x(index), y(bar.low)), paint);
      // naik = badan berongga, turun = badan penuh: arahnya terbaca tanpa warna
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
        final tall = bar.volume / most_volume * volume_height;
        canvas.drawRect(Rect.fromLTRB(x(index) - body / 2, bottom - tall, x(index) + body / 2, bottom), Paint()..color = up ? gain : loss);
      }
    }

    final last = bars.last;
    final tone = last.close >= bars.first.open ? gain_text : loss_text;
    if (last.close >= low && last.close <= high) {
      dashed(canvas, Offset(0, y(last.close)), Offset(width, y(last.close)), Paint()..color = tone.withValues(alpha: 0.8));
      tag(canvas, number(last.close), Offset(width + 2, y(last.close)), tone, background);
    }

    final at = cursor;
    if (at != null && at < bars.length) {
      final index = slot_of(bars[at]);
      dashed(canvas, Offset(x(index), 0), Offset(x(index), bottom), Paint()..color = muted);
      tag(canvas, number(bars[at].close), Offset(width + 2, y(bars[at].close)), surface_violet, ink);
    }
  }

  @override
  bool shouldRepaint(_IntradayPainter old) => true;
}
