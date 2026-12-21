import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import 'charts.dart';
import 'common.dart';
import 'glass.dart';
import 'logo.dart';
import 'price_chart.dart';
import 'skeleton.dart';
import 'solar_icon.dart';

const max_compare = 3;

/// Perubahan sejak hari pertama yang tampil, per hari di [days]. null: saham itu tidak punya harga hari itu.
List<double?> relative_change(List<String> days, List<Candle> candles) {
  final closes = {for (final candle in candles) candle.day: candle.close};
  double? base;
  final result = <double?>[];
  for (final day in days) {
    final close = closes[day];
    base ??= close;
    result.add(close == null || base == null ? null : close / base - 1);
  }
  return result;
}

/// Nilai per hari di [days] dari deret `{day, <key>}`; hari tanpa data (atau tanpa berita) dikosongkan.
List<double?> by_day(List<String> days, List<dynamic> series, String key) {
  final values = {
    for (final row in series)
      if (row['n'] != 0) row['day'] as String: (row[key] as num).toDouble(),
  };
  return [for (final day in days) values[day]];
}

/// Pilih saham pembanding; mengembalikan daftar baru, atau null kalau dibatalkan.
Future<List<String>?> pick_compare(BuildContext context, String ticker, List<String> current) {
  final picked = [...current];
  var query = '';
  return show_glass_dialog<List<String>>(
    context,
    max_width: 448,
    builder: (context) => StatefulBuilder(builder: (context, refresh) {
      final needle = query.trim().toLowerCase();
      final stocks = [
        for (final stock in Api.directory.values)
          if (stock['ticker'] != ticker && '${stock['ticker']} ${stock['name']}'.toLowerCase().contains(needle)) stock,
      ];
      return GlassDialogBody(
        title: 'Compare $ticker with',
        content: WDiv(
          className: 'h-[420px] flex flex-col items-stretch gap-2',
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Search ticker or company', prefixIcon: SolarIcon('magnifier')),
              onChanged: (value) => refresh(() => query = value),
            ),
            WText('${picked.length} of $max_compare selected', className: 'text-meta text-muted'),
            WDiv(
              className: 'flex-1',
              child: stocks.isEmpty
                  ? const Text('No matching stocks.')
                  : ListView.builder(
                      itemCount: stocks.length,
                      itemBuilder: (context, index) {
                        final name = stocks[index]['ticker'] as String;
                        final selected = picked.contains(name);
                        final full = !selected && picked.length >= max_compare;
                        return ListTile(
                          dense: true,
                          enabled: !full,
                          selected: selected,
                          selectedColor: primary_strong,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: StockLogo(name, size: 28),
                          title: Text(name),
                          subtitle: Text(stocks[index]['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: selected ? const SolarIcon('check-circle', size: 18) : null,
                          onTap: () => refresh(() => selected ? picked.remove(name) : picked.add(name)),
                        );
                      },
                    ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, picked), child: const Text('Compare')),
        ],
      );
    }),
  );
}

/// Perbandingan sampai empat saham: perubahan harga, tabel angka, sentimen, dan volatilitas.
class CompareView extends StatefulWidget {
  const CompareView({super.key, required this.tickers, required this.on_remove, required this.height});

  /// Saham halaman ini di urutan pertama, lalu pembandingnya.
  final List<String> tickers;
  final ValueChanged<String> on_remove;
  final double height;

  @override
  State<CompareView> createState() => _CompareViewState();
}

class _CompareViewState extends State<CompareView> {
  final prices = <String, Future<List<Candle>>>{};
  final details = <String, Future<dynamic>>{};
  final sentiments = <String, Future<List<dynamic>>>{};
  final volatilities = <String, Future<List<dynamic>>>{};
  var preset = '3M';
  int? cursor;

  Future<List<Candle>> load_prices(String ticker) {
    return prices[ticker] ??= () {
      final from = DateTime.now().toUtc().subtract(const Duration(days: price_history_days)).toIso8601String().substring(0, 10);
      return Api.get('/stocks/${Uri.encodeComponent(ticker)}/prices', {'from': from})
          .then((data) => [for (final row in data['prices'] as List) Candle.from(row)]);
    }()
      ..ignore();
  }

  Future<dynamic> load_detail(String ticker) =>
      details[ticker] ??= Api.get('/stocks/${Uri.encodeComponent(ticker)}')..ignore();

  Future<List<dynamic>> load_series(Map<String, Future<List<dynamic>>> cache, String ticker, String name,
          [Map<String, String>? query]) =>
      cache[ticker] ??= Api.get('/stocks/${Uri.encodeComponent(ticker)}/$name', query)
          .then((data) => data['series'] as List<dynamic>)
        ..ignore();

  Future<(List<List<Candle>>, List<dynamic>)> load() async => (
        await Future.wait([for (final ticker in widget.tickers) load_prices(ticker)]),
        await Future.wait([for (final ticker in widget.tickers) load_detail(ticker)]),
      );

  /// Sentimen dan volatilitas dimuat terpisah, supaya grafik harga tidak menunggu keduanya.
  Future<(List<List<dynamic>>, List<List<dynamic>>)> load_extra() async => (
        await Future.wait([
          for (final ticker in widget.tickers) load_series(sentiments, ticker, 'sentiment', {'days': '30'}),
        ]),
        await Future.wait([for (final ticker in widget.tickers) load_series(volatilities, ticker, 'volatility')]),
      );

  @override
  Widget build(BuildContext context) {
    return Loader<(List<List<Candle>>, List<dynamic>)>(
      key: ValueKey(widget.tickers.join(',')),
      skeleton: Skeleton.block(widget.height),
      load: load,
      builder: (context, data) => _content(context, data.$1, data.$2),
    );
  }

  Widget _content(BuildContext context, List<List<Candle>> candles, List<dynamic> infos) {
    final text = Theme.of(context).textTheme;
    final all_days = [for (final candle in candles.first) candle.day];
    if (all_days.length < 2) return const Text('Not enough prices to compare.');
    final days = all_days.sublist(max(0, all_days.length - range_days[preset]! - 1));
    final lines = [for (final series in candles) relative_change(days, series)];
    final at = cursor == null ? days.length - 1 : min(cursor!, days.length - 1);
    String change(double? value) => value == null ? '–' : '${value >= 0 ? '+' : '−'}${percent(value.abs())}';

    return WDiv(className: 'flex flex-col items-stretch gap-3', children: [
      TabsEdge(
        child: Wrap(children: [
          for (final name in range_days.keys)
            TextTab(name, selected: preset == name, on_tap: () => setState(() {
                  preset = name;
                  cursor = null;
                })),
        ]),
      ),
      WText('Change since ${short_date(days.first)}, shown on ${short_date(days[at])}', className: 'text-meta text-muted'),
      Wrap(spacing: 20, runSpacing: 8, children: [
        for (final (index, ticker) in widget.tickers.indexed)
          WDiv(className: 'inline-flex flex-row items-center gap-1.5', children: [
            WDiv(className: 'w-3 h-[3px]', backgroundColor: compare_colors[index]),
            WText(ticker, className: 'text-body font-medium text-ink'),
            Text(change(lines[index][at]), style: text.bodyMedium!.copyWith(fontFeatures: tabular)),
            if (index > 0)
              IconButton(
                tooltip: 'Remove $ticker',
                iconSize: 16,
                color: muted,
                visualDensity: VisualDensity.compact,
                icon: const SolarIcon('close-circle'),
                onPressed: () => widget.on_remove(ticker),
              ),
          ]),
      ]),
      Semantics(
        label: 'Comparison since ${short_date(days.first)}. '
            '${[for (final (index, ticker) in widget.tickers.indexed) '$ticker ${change(lines[index].last)}'].join(', ')}',
        child: LayoutBuilder(builder: (context, constraints) {
          void pick(Offset position) {
            final width = constraints.maxWidth - _ComparePainter.axis;
            final next = (position.dx / width * (days.length - 1)).round().clamp(0, days.length - 1);
            if (next != cursor) setState(() => cursor = next);
          }

          return MouseRegion(
            cursor: SystemMouseCursors.precise,
            onHover: (event) => pick(event.localPosition),
            onExit: (_) => setState(() => cursor = null),
            child: GestureDetector(
              onTapDown: (details) => pick(details.localPosition),
              onHorizontalDragUpdate: (details) => pick(details.localPosition),
              child: CustomPaint(
                size: Size(constraints.maxWidth, widget.height),
                painter: _ComparePainter(widget.tickers, lines, [for (final day in days) short_date(day)], cursor,
                    text.bodySmall!.copyWith(fontFeatures: tabular)),
              ),
            ),
          );
        }),
      ),
      _table(context, candles, infos, lines),
      Loader<(List<List<dynamic>>, List<List<dynamic>>)>(
        key: ValueKey('extra-${widget.tickers.join(',')}'),
        skeleton: Skeleton.block(170),
        load: load_extra,
        builder: (context, data) => _extra(context, data.$1, data.$2, days),
      ),
    ]);
  }

  Widget _extra(BuildContext context, List<List<dynamic>> sentiment, List<List<dynamic>> volatility, List<String> price_days) {
    final sentiment_days = [for (final row in sentiment.first) row['day'] as String];
    return WDiv(className: 'flex flex-col items-stretch gap-7', children: [
      const SizedBox.shrink(),
      _MiniCompare(
        title: 'Daily sentiment, 30 days',
        note: '−1 negative to +1 positive',
        tickers: widget.tickers,
        days: sentiment_days,
        lines: [for (final series in sentiment) by_day(sentiment_days, series, 's')],
        format: score,
      ),
      _MiniCompare(
        title: 'Estimated daily volatility, $preset',
        note: 'Higher means the price moves more, in either direction',
        tickers: widget.tickers,
        days: price_days,
        lines: [for (final series in volatility) by_day(price_days, series, 'sigma')],
        format: (value) => percent(value),
        from_zero: false,
      ),
    ]);
  }

  Widget _table(BuildContext context, List<List<Candle>> candles, List<dynamic> infos, List<List<double?>> lines) {
    final text = Theme.of(context).textTheme;
    final figure = text.bodyMedium!.copyWith(fontFeatures: tabular);
    Widget row(Widget first, List<Widget> cells) => WDiv(
          className: 'py-[7px] flex flex-row items-center gap-2',
          children: [
            WDiv(className: 'w-[72px]', child: first),
            for (final cell in cells)
              WDiv(
                className: 'flex-1',
                child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: cell),
              ),
          ],
        );
    return WDiv(className: 'flex flex-col items-stretch', children: [
      row(WText('Stock', className: 'text-meta font-medium text-muted'), [
        WText('Last', className: 'text-meta font-medium text-muted'),
        WText('1 day', className: 'text-meta font-medium text-muted'),
        WText('$preset change', className: 'text-meta font-medium text-muted'),
        WText('Daily vol.', className: 'text-meta font-medium text-muted'),
        WText('Sentiment', className: 'text-meta font-medium text-muted'),
      ]),
      for (final (index, ticker) in widget.tickers.indexed)
        row(WText(ticker, className: 'text-body font-medium text-ink'), () {
          final series = candles[index];
          final volatility = infos[index]['volatility'] as Map<String, dynamic>?;
          final sentiment = infos[index]['sentiment'] as Map<String, dynamic>?;
          final latest = lines[index].lastWhere((value) => value != null, orElse: () => null);
          return <Widget>[
            Text(series.isEmpty ? '–' : usd(series.last.close), style: figure),
            if (series.length < 2) Text('–', style: figure) else ChangeText(series.last.close / series[series.length - 2].close - 1),
            if (latest == null) Text('–', style: figure) else ChangeText(latest),
            Text(volatility == null ? '–' : percent(volatility['sigma_1'] as num, 2), style: figure),
            if (sentiment == null)
              Text('–', style: figure)
            else
              SentimentText(sentiment['badge'] as String, value: sentiment['s'] as num?),
          ];
        }()),
    ]);
  }
}

class _ComparePainter extends CustomPainter {
  _ComparePainter(this.tickers, this.lines, this.labels, this.cursor, this.style, {this.format, this.from_zero = true});

  static const axis = 64.0;

  final List<String> tickers;
  final List<List<double?>> lines;
  final List<String> labels;
  final int? cursor;
  final TextStyle style;
  final String Function(double)? format;

  /// Sumbu selalu memuat nol (perubahan harga, sentimen); volatilitas tidak perlu.
  final bool from_zero;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final line in lines) ...line.nonNulls, if (from_zero) 0.0];
    if (values.isEmpty || labels.length < 2) return;
    var low = values.reduce(min), high = values.reduce(max);
    final pad = high == low ? 0.01 : (high - low) * 0.08;
    low -= pad;
    high += pad;
    final width = size.width - axis;
    final bottom = size.height - 22;
    double x(int i) => width * i / (labels.length - 1);
    double y(double value) => 8 + (high - value) / (high - low) * (bottom - 16);

    void write(String value, Offset at, TextStyle text_style) {
      final painter = TextPainter(text: TextSpan(text: value, style: text_style), textDirection: TextDirection.ltr)..layout();
      painter.paint(canvas, at);
      painter.dispose();
    }

    for (final tick in nice_ticks(low, high)) {
      canvas.drawLine(
          Offset(0, y(tick)),
          Offset(width, y(tick)),
          Paint()
            ..color = tick == 0 ? muted : border
            ..strokeWidth = 0.7);
      write(format?.call(tick) ?? percent(tick, 0), Offset(width + 8, y(tick) - 9), style);
    }
    write(labels.first, Offset(0, bottom + 4), style);
    final end = TextPainter(text: TextSpan(text: labels.last, style: style), textDirection: TextDirection.ltr)..layout();
    end.paint(canvas, Offset(width - end.width, bottom + 4));
    end.dispose();

    // saham halaman ini digambar terakhir supaya di atas
    for (var index = lines.length - 1; index >= 0; index--) {
      final path = Path();
      var drawing = false;
      for (var i = 0; i < lines[index].length; i++) {
        final value = lines[index][i];
        if (value == null) continue;
        drawing ? path.lineTo(x(i), y(value)) : path.moveTo(x(i), y(value));
        drawing = true;
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = compare_colors[index]
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = index == 0 ? 2.5 : 1.6);
    }

    if (cursor != null) {
      final at = min(cursor!, labels.length - 1);
      canvas.drawLine(Offset(x(at), 0), Offset(x(at), bottom), Paint()..color = muted);
      for (final (index, line) in lines.indexed) {
        final value = line[at];
        if (value != null) canvas.drawCircle(Offset(x(at), y(value)), 3.5, Paint()..color = compare_colors[index]);
      }
    }
  }

  @override
  bool shouldRepaint(_ComparePainter old) => old.lines != lines || old.cursor != cursor || old.tickers != tickers;
}

/// Satu grafik garis pembanding dengan judul, nilai per saham, dan garis sorot sendiri.
class _MiniCompare extends StatefulWidget {
  const _MiniCompare(
      {required this.title,
      required this.note,
      required this.tickers,
      required this.days,
      required this.lines,
      required this.format,
      this.from_zero = true});

  final String title;
  final String note;
  final List<String> tickers;
  final List<String> days;
  final List<List<double?>> lines;
  final String Function(double) format;
  final bool from_zero;

  @override
  State<_MiniCompare> createState() => _MiniCompareState();
}

class _MiniCompareState extends State<_MiniCompare> {
  int? cursor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final days = widget.days;
    final head = WDiv(className: 'flex flex-col items-start', children: [
      Semantics(header: true, child: WText(widget.title, className: 'text-heading font-medium text-ink')),
      WText(widget.note, className: 'text-meta text-muted'),
    ]);
    if (days.length < 2) {
      return WDiv(className: 'flex flex-col items-start', children: [head, const Text('No data yet.')]);
    }
    final at = cursor == null ? days.length - 1 : min(cursor!, days.length - 1);
    // tanpa sorotan: nilai terakhir yang ada, karena hari terakhir bisa kosong
    String value(List<double?> line) {
      final shown = cursor == null ? line.lastWhere((v) => v != null, orElse: () => null) : line[at];
      return shown == null ? '–' : widget.format(shown);
    }

    return WDiv(className: 'flex flex-col items-stretch gap-2', children: [
      head,
      Wrap(spacing: 20, runSpacing: 4, children: [
        for (final (index, ticker) in widget.tickers.indexed)
          WDiv(className: 'inline-flex flex-row items-center gap-1.5', children: [
            WDiv(className: 'w-3 h-[3px]', backgroundColor: compare_colors[index]),
            WText(ticker, className: 'text-body font-medium text-ink'),
            Text(value(widget.lines[index]), style: text.bodyMedium!.copyWith(fontFeatures: tabular)),
          ]),
        WText(cursor == null ? 'latest' : short_date(days[at]), className: 'text-meta text-muted'),
      ]),
      Semantics(
        label: '${widget.title}. '
            '${[for (final (index, ticker) in widget.tickers.indexed) '$ticker ${value(widget.lines[index])}'].join(', ')}',
        child: LayoutBuilder(builder: (context, constraints) {
          void pick(Offset position) {
            final width = constraints.maxWidth - _ComparePainter.axis;
            final next = (position.dx / width * (days.length - 1)).round().clamp(0, days.length - 1);
            if (next != cursor) setState(() => cursor = next);
          }

          return MouseRegion(
            cursor: SystemMouseCursors.precise,
            onHover: (event) => pick(event.localPosition),
            onExit: (_) => setState(() => cursor = null),
            child: GestureDetector(
              onTapDown: (details) => pick(details.localPosition),
              onHorizontalDragUpdate: (details) => pick(details.localPosition),
              child: CustomPaint(
                size: Size(constraints.maxWidth, 170),
                painter: _ComparePainter(widget.tickers, widget.lines, [for (final day in days) short_date(day)], cursor,
                    text.bodySmall!.copyWith(fontFeatures: tabular),
                    format: widget.format, from_zero: widget.from_zero),
              ),
            ),
          );
        }),
      ),
    ]);
  }
}
