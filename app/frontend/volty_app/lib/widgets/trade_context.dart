import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'charts.dart' show nice_ticks;
import 'common.dart';
import 'intraday_chart.dart' show Bar, latest_session;
import 'logo.dart';
import 'price_chart.dart' show Candle, compact;
import 'skeleton.dart';
import 'trading.dart';

const _three_months = 63;

/// Data asli tentang saham yang sedang diorder, di samping (atau di bawah) wizard: grafik close 3 bulan dengan
/// harga live, angka kunci, posisi dan order yang menunggu, lalu berita terbaru. Blok tanpa data tidak tampil.
class TradeContext extends StatefulWidget {
  const TradeContext({super.key, required this.ticker, this.on_sell, this.show_position = true});

  final String ticker;

  /// Lebar: posisi tampil di bawah wizard (lihat [TradePosition]), supaya kedua kolom kira-kira sama tinggi.
  final bool show_position;

  /// Membuka alur jual untuk sejumlah saham (dari "Your position").
  final void Function(int qty)? on_sell;

  @override
  State<TradeContext> createState() => _TradeContextState();
}

class _TradeContextState extends State<TradeContext> {
  late final Future<List<Candle>> daily = load_daily();
  late final Future<List<Bar>> session = load_session();
  late final Future<Map<String, dynamic>> detail = Api.detail(widget.ticker)..ignore();
  late final Future<List<dynamic>> news = load_news();
  late final Future<List<dynamic>> figures = Future.wait<dynamic>([
    daily.then<dynamic>((value) => value, onError: (_) => null),
    session.then<dynamic>((value) => value, onError: (_) => null),
    detail.then<dynamic>((value) => value, onError: (_) => null),
  ]);

  String get path => '/stocks/${Uri.encodeComponent(widget.ticker)}';

  Future<List<Candle>> load_daily() {
    final from = DateTime.now().toUtc().subtract(const Duration(days: 100)).toIso8601String().substring(0, 10);
    return Api.get('$path/prices', {'from': from}).then((data) {
      final candles = [for (final row in data['prices'] as List) Candle.from(row)];
      return candles.length > _three_months ? candles.sublist(candles.length - _three_months) : candles;
    })
      ..ignore();
  }

  Future<List<Bar>> load_session() {
    return Api.get('$path/intraday').then((data) {
      final bars = [for (final row in data['bars'] as List) Bar.from(row as Map<String, dynamic>)];
      return latest_session(bars);
    })
      ..ignore();
  }

  /// Berita hari sentimen ini (sama dengan halaman saham); kalau kurang dari 4, ditambah yang terbaru dari hari sebelumnya.
  Future<List<dynamic>> load_news() async {
    final today = await Api.get('/news/today', {'ticker': widget.ticker}) as Map<String, dynamic>;
    final items = [...today['items'] as List];
    if (items.length < 4) {
      try {
        final older = await Api.get('/news/search', {'q': widget.ticker, 'page': '1'}) as Map<String, dynamic>;
        final seen = {for (final item in items) item['id']};
        for (final item in older['items'] as List) {
          final tickers = (item['tickers'] as List?) ?? const [];
          if (tickers.contains(widget.ticker) && !seen.contains(item['id'])) items.add(item);
        }
      } catch (_) {}
    }
    return items.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-10', children: [
      FutureBuilder<List<Candle>>(
        future: daily,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const SizedBox.shrink();
          if (!snapshot.hasData) return _skeleton_section(Skeleton.block(_ChartSection.height + 28));
          if (snapshot.data!.length < 2) return const SizedBox.shrink();
          return _ChartSection(ticker: widget.ticker, candles: snapshot.data!);
        },
      ),
      FutureBuilder<List<dynamic>>(
        future: figures,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return _skeleton_section(Skeleton.lines(4));
          final data = snapshot.data!;
          return _KeyFigures(
            ticker: widget.ticker,
            candles: data[0] as List<Candle>?,
            session: data[1] as List<Bar>?,
            detail: data[2] as Map<String, dynamic>?,
          );
        },
      ),
      if (widget.show_position) TradePosition(ticker: widget.ticker, on_sell: widget.on_sell),
      FutureBuilder<List<dynamic>>(
        future: news,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const SizedBox.shrink();
          if (!snapshot.hasData) return _skeleton_section(Skeleton.lines(5));
          if (snapshot.data!.isEmpty) return const SizedBox.shrink();
          return _Headlines(items: snapshot.data!);
        },
      ),
    ]);
  }

  Widget _skeleton_section(Widget body) => WDiv(className: 'flex flex-col items-stretch gap-3', children: [
        const SizedBox(width: 120, child: _HeadingBone()),
        body,
      ]);
}

/// "Your position" dan order yang menunggu untuk saham ini; tidak tampil sama sekali kalau keduanya kosong.
class TradePosition extends StatefulWidget {
  const TradePosition({super.key, required this.ticker, this.on_sell});

  final String ticker;
  final void Function(int qty)? on_sell;

  @override
  State<TradePosition> createState() => _TradePositionState();
}

class _TradePositionState extends State<TradePosition> {
  late final trading = TradingController(widget.ticker);

  @override
  void dispose() {
    trading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: trading,
      builder: (context, _) {
        final has_position = trading.position != null;
        final has_orders = trading.open_orders.isNotEmpty;
        if (!has_position && !has_orders) return const SizedBox.shrink();
        return WDiv(className: 'flex flex-col items-stretch gap-6', children: [
          if (has_position)
            PositionCard(
              controller: trading,
              ticker: widget.ticker,
              on_sell: () => widget.on_sell?.call(1),
              on_sell_all: () => widget.on_sell?.call(trading.held),
            ),
          if (has_orders) OpenOrders(controller: trading),
        ]);
      },
    );
  }
}

class _HeadingBone extends StatelessWidget {
  const _HeadingBone();

  @override
  Widget build(BuildContext context) => Skeleton.block(18);
}

Widget _heading(String title, [Widget? trailing]) => WDiv(className: 'flex flex-row items-baseline gap-3', children: [
      Expanded(child: Semantics(header: true, child: WText(title, className: 'text-heading font-medium text-ink'))),
      ?trailing,
    ]);

/// Grafik close harian 3 bulan. Harga live tidak masuk garis harian: ia titik tersendiri di ujung kanan.
class _ChartSection extends StatelessWidget {
  const _ChartSection({required this.ticker, required this.candles});

  static const height = 220.0;

  final String ticker;
  final List<Candle> candles;

  @override
  Widget build(BuildContext context) {
    final first = candles.first.close;
    final last = candles.last.close;
    final change = first == 0 ? 0.0 : last / first - 1;
    final tone = change >= 0 ? gain_text : loss_text;
    return WDiv(className: 'flex flex-col items-stretch gap-3', children: [
      _heading('Last 3 months', ChangeText(change)),
      LiveBuilder(
        builder: (context) => _CloseChart(
          ticker: ticker,
          candles: candles,
          live: LivePrices.quotes.value[ticker],
          color: tone,
          height: height,
        ),
      ),
    ]);
  }
}

class _CloseChart extends StatefulWidget {
  const _CloseChart({required this.ticker, required this.candles, required this.live, required this.color, required this.height});

  final String ticker;
  final List<Candle> candles;
  final LiveQuote? live;
  final Color color;
  final double height;

  @override
  State<_CloseChart> createState() => _CloseChartState();
}

class _CloseChartState extends State<_CloseChart> with SingleTickerProviderStateMixin {
  // satu denyut di titik live setiap kali bar 5 menit baru tiba; tidak berulang sendiri
  late final pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  int? cursor;

  @override
  void didUpdateWidget(_CloseChart old) {
    super.didUpdateWidget(old);
    final before = old.live?.ts;
    final now = widget.live?.ts;
    if (before != null && now != null && now.isAfter(before) && !MediaQuery.disableAnimationsOf(context)) {
      pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  void point_at(double dx, double line_width) {
    final count = widget.candles.length;
    if (dx < 0 || dx > line_width + 12) {
      if (cursor != null) setState(() => cursor = null);
      return;
    }
    final index = (dx / line_width * (count - 1)).round().clamp(0, count - 1);
    if (index != cursor) setState(() => cursor = index);
  }

  void leave() {
    if (cursor != null) setState(() => cursor = null);
  }

  @override
  Widget build(BuildContext context) {
    final candles = widget.candles;
    final live = widget.live;
    final style = Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: tabular);
    final description = 'Daily closes of ${widget.ticker} from ${short_date(candles.first.day)} to ${short_date(candles.last.day)}, '
        '${usd(candles.first.close)} to ${usd(candles.last.close)}';
    return WDiv(className: 'flex flex-col items-stretch gap-2', children: [
      LayoutBuilder(builder: (context, constraints) {
        final line_width = _ClosePainter.line_width(constraints.maxWidth, live != null);
        return Semantics(
          label: description,
          child: MouseRegion(
            onHover: (event) => point_at(event.localPosition.dx, line_width),
            onExit: (_) => leave(),
            child: GestureDetector(
              onTapDown: (details) => point_at(details.localPosition.dx, line_width),
              onHorizontalDragUpdate: (details) => point_at(details.localPosition.dx, line_width),
              onHorizontalDragEnd: (_) => leave(),
              child: CustomPaint(
                size: Size(constraints.maxWidth, widget.height),
                painter: _ClosePainter(
                  candles: candles,
                  live: live?.price,
                  cursor: cursor,
                  color: widget.color,
                  style: style,
                  pulse: pulse,
                ),
              ),
            ),
          ),
        );
      }),
      SizedBox(height: 20, child: _readout(style)),
    ]);
  }

  /// Satu baris di bawah grafik: nilai saat disorot, selain itu keterangannya.
  Widget _readout(TextStyle style) {
    final candles = widget.candles;
    final index = cursor;
    if (index != null) {
      final candle = candles[index];
      final change = index == 0 ? null : candle.close / candles[index - 1].close - 1;
      return Text.rich(
        TextSpan(children: [
          TextSpan(text: '${date_label(candle.day)}   ', style: style),
          TextSpan(text: 'Close ${usd(candle.close)}', style: style.copyWith(color: ink)),
          if (change != null)
            TextSpan(
              text: '   ${change >= 0 ? '↑' : '↓'} ${percent(change.abs(), 2)}',
              style: style.copyWith(color: change >= 0 ? gain_text : loss_text),
            ),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final live = widget.live;
    return Text(
      live == null ? 'Daily closes, last ${short_date(candles.last.day)}' : 'Daily closes · dot: live price, ${LivePrices.note_for(live)}',
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _ClosePainter extends CustomPainter {
  _ClosePainter({
    required this.candles,
    required this.live,
    required this.cursor,
    required this.color,
    required this.style,
    required this.pulse,
  }) : super(repaint: pulse);

  static const axis_width = 56.0;
  static const axis_height = 22.0;
  static const live_slot = 20.0;

  final List<Candle> candles;
  final double? live;
  final int? cursor;
  final Color color;
  final TextStyle style;
  final Animation<double> pulse;

  static double line_width(double width, bool has_live) => max(width - axis_width - (has_live ? live_slot : 0), 1.0);

  TextPainter label(String value, [Color tone = muted]) =>
      TextPainter(text: TextSpan(text: value, style: style.copyWith(color: tone)), textDirection: TextDirection.ltr)..layout();

  void tag(Canvas canvas, String value, double plot_width, double at_y, Color fill, Color tone) {
    final text = label(value, tone);
    final rect = Rect.fromLTWH(plot_width + 4, at_y - text.height / 2 - 1, text.width + 8, text.height + 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = fill);
    text.paint(canvas, Offset(rect.left + 4, rect.top + 1));
    text.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final count = candles.length;
    final plot_width = max(size.width - axis_width, 1.0);
    final width = line_width(size.width, live != null);
    final bottom = size.height - axis_height;

    var low = double.infinity, high = double.negativeInfinity;
    for (final candle in candles) {
      low = min(low, candle.close);
      high = max(high, candle.close);
    }
    if (live != null) {
      low = min(low, live!);
      high = max(high, live!);
    }
    final pad = high == low ? max(high.abs() * 0.05, 1e-6) : (high - low) * 0.08;
    low -= pad;
    high += pad;
    double x(int i) => count == 1 ? 0 : i / (count - 1) * width;
    double y(double value) => 6 + (high - value) / (high - low) * (bottom - 12);

    final grid = Paint()
      ..color = border.withValues(alpha: 0.7)
      ..strokeWidth = 0.7;
    final ticks = nice_ticks(low, high, 4);
    final digits = ticks.every((value) => value == value.roundToDouble()) ? 0 : 2;
    for (final value in ticks) {
      canvas.drawLine(Offset(0, y(value)), Offset(plot_width, y(value)), grid);
      final text = label(number(value, digits));
      text.paint(canvas, Offset(plot_width + 8, y(value) - text.height / 2));
      text.dispose();
    }

    var last_right = double.negativeInfinity;
    for (final index in {0, count ~/ 3, count * 2 ~/ 3, count - 1}) {
      final text = label(short_date(candles[index].day));
      final left = (x(index) - text.width / 2).clamp(0.0, max(0.0, plot_width - text.width)).toDouble();
      if (left > last_right + 12) {
        text.paint(canvas, Offset(left, bottom + 5));
        last_right = left + text.width;
      }
      text.dispose();
    }

    final line = Path();
    for (var i = 0; i < count; i++) {
      i == 0 ? line.moveTo(x(i), y(candles[i].close)) : line.lineTo(x(i), y(candles[i].close));
    }
    final area = Path.from(line)
      ..lineTo(x(count - 1), bottom)
      ..lineTo(x(0), bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, width, bottom)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );

    if (live != null) {
      final from = Offset(x(count - 1), y(candles.last.close));
      final to = Offset(width + live_slot - 6, y(live!));
      final dots = Paint()
        ..color = muted
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      final length = (to - from).distance;
      for (var at = 3.0; at < length - 5; at += 4) {
        canvas.drawCircle(from + (to - from) * (at / length), 0.6, dots);
      }
      final t = pulse.value;
      if (t > 0 && t < 1) {
        canvas.drawCircle(
          to,
          4 + 14 * Curves.easeOut.transform(t),
          Paint()
            ..color = ink.withValues(alpha: 0.5 * (1 - t))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      canvas.drawCircle(to, 5.5, Paint()..color = background);
      canvas.drawCircle(to, 4, Paint()..color = ink);
      if (cursor == null) tag(canvas, number(live!), plot_width, to.dy, surface_violet, ink);
    }

    final index = cursor;
    if (index != null) {
      final point = Offset(x(index), y(candles[index].close));
      canvas.drawLine(
        Offset(point.dx, 0),
        Offset(point.dx, bottom),
        Paint()
          ..color = ink.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        Offset(0, point.dy),
        Offset(plot_width, point.dy),
        Paint()
          ..color = ink.withValues(alpha: 0.18)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(point, 5.5, Paint()..color = background);
      canvas.drawCircle(point, 4, Paint()..color = color);
      tag(canvas, number(candles[index].close), plot_width, point.dy, ink, background);
    }
  }

  @override
  bool shouldRepaint(_ClosePainter old) =>
      old.candles != candles || old.live != live || old.cursor != cursor || old.color != color || old.style != style;
}

/// Angka kunci sebagai label/nilai dua kolom, tanpa kotak dan tanpa garis. Yang datanya tidak ada dilewati.
class _KeyFigures extends StatelessWidget {
  const _KeyFigures({required this.ticker, this.candles, this.session, this.detail});

  final String ticker;
  final List<Candle>? candles;
  final List<Bar>? session;
  final Map<String, dynamic>? detail;

  @override
  Widget build(BuildContext context) {
    return LiveBuilder(builder: (context) {
      final cells = _cells(LivePrices.quotes.value[ticker]);
      if (cells.isEmpty) return const SizedBox.shrink();
      return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
        _heading('Key figures'),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 560 ? 3 : 2;
          final rows = <Widget>[];
          for (var start = 0; start < cells.length; start += columns) {
            rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
              for (var i = start; i < start + columns; i++) Expanded(child: i < cells.length ? cells[i] : const SizedBox()),
            ]));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: rows);
        }),
      ]);
    });
  }

  Widget _cell(String label, Widget value) => WDiv(className: 'flex flex-col items-start gap-1', children: [
        WText(label, className: 'text-meta text-muted'),
        value,
      ]);

  Widget _value(String value) => Text(value, style: display_style(size_body, weight: FontWeight.w400));

  String _range(double low, double high) => '${usd(low)} – ${usd(high)}';

  List<Widget> _cells(LiveQuote? live) {
    final cells = <Widget>[];
    final daily = candles ?? const <Candle>[];
    final bars = session ?? const <Bar>[];

    if (live?.prev_close != null) {
      cells.add(_cell('Previous close', _value(usd(live!.prev_close!))));
    } else if (daily.isNotEmpty) {
      cells.add(_cell('Close, ${short_date(daily.last.day)}', _value(usd(daily.last.close))));
    }

    if (bars.isNotEmpty) {
      final day = ny_day(bars.first.ts);
      final when = day == ny_day(DateTime.now().toUtc()) ? 'today' : short_date(day);
      var low = bars.first.low, high = bars.first.high;
      for (final bar in bars) {
        low = min(low, bar.low);
        high = max(high, bar.high);
      }
      if (live != null && live.session_day == day) {
        low = min(low, live.price);
        high = max(high, live.price);
      }
      cells.add(_cell('Open, $when', _value(usd(bars.first.open))));
      cells.add(_cell('Day range, $when', _value(_range(low, high))));
    }

    if (daily.length >= 2) {
      var low = daily.first.low, high = daily.first.high;
      num volume = 0;
      for (final candle in daily) {
        low = min(low, candle.low);
        high = max(high, candle.high);
        volume += candle.volume;
      }
      cells.add(_cell('3-month range', _value(_range(low, high))));
      if (daily.last.volume > 0) {
        cells.add(_cell('Volume, ${short_date(daily.last.day)}', _value(compact(daily.last.volume))));
        cells.add(_cell('Average volume, 3 months', _value(compact(volume / daily.length))));
      }
    }

    final sentiment = detail?['sentiment'] as Map<String, dynamic>?;
    if (sentiment != null && sentiment['badge'] != null) {
      cells.add(_cell('Sentiment, ${short_date(sentiment['day'] as String?)}',
          SentimentText(sentiment['badge'] as String, value: sentiment['s'] as num?)));
    }
    final meter = detail?['volatility'] as Map<String, dynamic>?;
    if (meter != null && meter['sigma_1'] != null) {
      cells.add(Tooltip(
        message: 'Estimated daily volatility, ${short_date(meter['as_of_day'] as String?)}',
        child: _cell('Daily volatility', _value(percent(meter['sigma_1'] as num, 2))),
      ));
    }
    return cells;
  }
}

/// 3 sampai 4 judul terbaru untuk saham ini: waktu dan skor bertanda, lalu judulnya dalam warna sentimen.
class _Headlines extends StatelessWidget {
  const _Headlines({required this.items});

  final List<dynamic> items;

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-2', children: [
      _heading('Latest news'),
      for (final item in items) _Headline(item as Map<String, dynamic>, key: ValueKey(item['id'])),
    ]);
  }
}

class _Headline extends StatefulWidget {
  const _Headline(this.item, {super.key});

  final Map<String, dynamic> item;

  @override
  State<_Headline> createState() => _HeadlineState();
}

class _HeadlineState extends State<_Headline> {
  var hovered = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final item = widget.item;
    final label = item['label'] as String?;
    final label_name = sentiment_labels[label] ?? '$label';
    final value = item['score'] as num? ?? 0;
    final tone = sentiment_color(label);
    return Semantics(
      link: true,
      child: Tooltip(
        message: '${item['source']} · opens the article',
        waitDuration: const Duration(milliseconds: 500),
        child: MouseRegion(
          onEnter: (_) => setState(() => hovered = true),
          onExit: (_) => setState(() => hovered = false),
          child: Tappable(
            hover: Colors.transparent,
            corner: 4,
            on_tap: () => open_article(context, item['url'] as String?),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: WDiv(className: 'flex flex-col items-start gap-1 axis-max', children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: time_wib(item['published_at'] as String?), style: text.bodySmall),
                    TextSpan(text: '   ', style: text.bodySmall),
                    TextSpan(
                      text: score(value),
                      semanticsLabel: '$label_name, score ${score(value)}',
                      style: text.labelMedium!.copyWith(fontFeatures: tabular, color: tone),
                    ),
                  ]),
                ),
                Text(
                  item['title'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium!.copyWith(
                    color: tone,
                    height: 1.45,
                    decoration: hovered ? TextDecoration.underline : null,
                    decorationColor: tone.withValues(alpha: 0.6),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
