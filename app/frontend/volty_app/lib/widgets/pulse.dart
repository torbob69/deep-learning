import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import 'charts.dart';
import 'common.dart';
import 'day_news.dart';
import 'market.dart';
import 'skeleton.dart';

/// (hari, rata-rata perubahan sejak hari pertama) dari semua saham, bobot sama.
List<(String, double)> average_change(List<Quote> quotes) {
  final totals = <String, double>{};
  final counts = <String, int>{};
  for (final quote in quotes) {
    for (var i = 0; i < quote.days.length; i++) {
      final day = quote.days[i];
      totals[day] = (totals[day] ?? 0) + quote.closes[i] / quote.closes.first - 1;
      counts[day] = (counts[day] ?? 0) + 1;
    }
  }
  final days = totals.keys.toList()..sort();
  return [for (final day in days) (day, totals[day]! / counts[day]!)];
}

/// Skor sentimen pasar per hari: rata-rata skor tiap saham, dibobot jumlah artikelnya.
List<(String, double, int)> average_sentiment(Iterable<List<dynamic>> all_series) {
  final totals = <String, double>{};
  final counts = <String, int>{};
  for (final series in all_series) {
    for (final row in series) {
      final n = (row['n'] as num).toInt();
      if (n == 0) continue;
      final day = row['day'] as String;
      totals[day] = (totals[day] ?? 0) + (row['s'] as num) * n;
      counts[day] = (counts[day] ?? 0) + n;
    }
  }
  final days = totals.keys.toList()..sort();
  return [for (final day in days) (day, totals[day]! / counts[day]!, counts[day]!)];
}

/// Angka besar di kiri, keterangan di kanan.
Widget _figure(BuildContext context, Widget figure, String note) {
  // Wrap: di layar sempit keterangan turun ke baris bawah
  return WDiv(
    className: 'wrap justify-between items-center gap-x-3',
    children: [figure, Text(note, style: Theme.of(context).textTheme.bodySmall)],
  );
}

/// Tren harga 50 saham selama 1 bulan.
class MarketTrend extends StatelessWidget {
  const MarketTrend({super.key, this.refresh = 0});

  final int refresh;

  @override
  Widget build(BuildContext context) {
    return Loader<List<Quote>>(refresh: refresh, load: load_quotes, builder: _trend, skeleton: Skeleton.block(170));
  }

  Widget _trend(BuildContext context, List<Quote> quotes) {
    final series = average_change(quotes);
    final last = series.last.$2;
    final color = last >= 0 ? gain_text : loss_text;
    return Panel(
      title: 'Market, past month',
      child: WDiv(className: 'flex flex-col items-stretch gap-3 axis-max', children: [
        _figure(context, Text('${last >= 0 ? '↑' : '↓'} ${percent(last.abs(), 2)}', style: display_style(size_hero, color: color)),
            '${quotes.length}-stock average'),
        Chart(
          description: 'Average price change of ${quotes.length} stocks over the past month',
          height: 132,
          x_labels: [for (final point in series) short_date(point.$1)],
          series: [Series('Average', [for (final point in series) point.$2], color)],
          format: (value) => percent(value),
          glow: true,
          bird: true,
        ),
      ]),
    );
  }
}

/// Tren sentimen berita semua saham selama 30 hari.
class SentimentTrend extends StatelessWidget {
  const SentimentTrend({super.key, this.refresh = 0});

  final int refresh;

  // saham yang gagal dimuat dilewati, sama seperti load_quotes
  // ponytail: satu permintaan per saham; ganti dengan endpoint ringkasan pasar kalau terasa lambat
  Future<List<(String, double, int)>> load_sentiment() async {
    final stocks = await Api.stocks();
    final all = await Future.wait([
      for (final stock in stocks)
        Api.month_sentiment(stock['ticker'] as String).catchError((Object _) => <dynamic>[]),
    ]);
    return average_sentiment(all);
  }

  @override
  Widget build(BuildContext context) {
    return Loader<List<(String, double, int)>>(
        refresh: refresh, load: load_sentiment, builder: _sentiment, skeleton: Skeleton.block(170));
  }

  Widget _sentiment(BuildContext context, List<(String, double, int)> series) {
    if (series.isEmpty) {
      return const Panel(title: 'News sentiment, 30 days', child: Text('No sentiment data yet.'));
    }
    final (_, last, count) = series.last;
    // ambang yang sama dengan label berita
    final label = last >= 0.15 ? 'positive' : (last <= -0.15 ? 'negative' : 'neutral');
    return Panel(
      title: 'News sentiment, 30 days',
      child: WDiv(className: 'flex flex-col items-stretch gap-3 axis-max', children: [
        _figure(
            context,
            WDiv(className: 'flex flex-row items-center gap-2.5', children: [
              Text(score(last), style: display_style(size_hero)),
              Flexible(child: SentimentText(label)),
            ]),
            '${articles(count)}, scale −1 to +1'),
        DayNewsChart(
          days: [for (final point in series) point.$1],
          plot_height: 120,
          chart: (held, on_hover, on_tap, on_exit) => Chart(
            description: 'Average daily news sentiment of all stocks over 30 days',
            height: 120,
            x_labels: [for (final point in series) short_date(point.$1)],
            series: [Series('Sentiment', [for (final point in series) point.$2], ink, split_zero: true)],
            format: score,
            glow: true,
            held: held,
            on_hover: on_hover,
            on_tap: on_tap,
            on_exit: on_exit,
          ),
        ),
      ]),
    );
  }
}
