import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'charts.dart';
import 'common.dart';
import 'skeleton.dart';

/// Bid dan ask IEX terakhir satu saham; dimuat ulang tiap ada harga live baru untuknya.
class QuoteFigure extends StatefulWidget {
  const QuoteFigure(this.ticker, {super.key});

  final String ticker;

  @override
  State<QuoteFigure> createState() => _QuoteFigureState();
}

class _QuoteFigureState extends State<QuoteFigure> {
  Map<String, dynamic>? quote;
  DateTime? seen;

  @override
  void initState() {
    super.initState();
    seen = LivePrices.quotes.value[widget.ticker]?.ts;
    LivePrices.quotes.addListener(changed);
    fetch();
  }

  @override
  void dispose() {
    LivePrices.quotes.removeListener(changed);
    super.dispose();
  }

  void changed() {
    final ts = LivePrices.quotes.value[widget.ticker]?.ts;
    if (ts == null || ts == seen) return;
    seen = ts;
    fetch();
  }

  Future<void> fetch() async {
    try {
      final data = await Api.get('/stocks/${Uri.encodeComponent(widget.ticker)}/quote') as Map<String, dynamic>;
      if (mounted) setState(() => quote = data['quote'] as Map<String, dynamic>?);
    } catch (_) {
      // bid dan ask hanya pelengkap harga; kalau gagal, bagian ini tidak tampil
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = quote;
    if (data == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final bid = data['bid'] as num?, ask = data['ask'] as num?;
    final spread = data['spread'] as num?, spread_pct = data['spread_pct'] as num?;
    final when = DateTime.parse(data['ts'] as String).toUtc();
    final notes = [
      if (spread != null && spread_pct != null) 'Spread ${usd(spread)} (${percent(spread_pct, 2)})',
      if (data['stale'] == true) 'quote from ${short_date(ny_day(when))}, ${ny_clock(when)} NY',
    ];
    return WDiv(className: 'inline-flex flex-col items-start gap-0.5', children: [
      WText('Bid / Ask, IEX', className: 'text-meta text-muted'),
      Semantics(
        label: 'Bid ${bid == null ? 'none' : usd(bid)}, ask ${ask == null ? 'none' : usd(ask)}',
        child: ExcludeSemantics(
          child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(bid == null ? '–' : usd(bid), style: text.headlineSmall!.copyWith(color: gain_text)),
            Text('/', style: text.headlineSmall!.copyWith(color: muted)),
            Text(ask == null ? '–' : usd(ask), style: text.headlineSmall!.copyWith(color: loss_text)),
          ]),
        ),
      ),
      if (notes.isNotEmpty) WText(notes.join(', '), className: 'text-meta text-muted'),
    ]);
  }
}

String _rate(num value) => number(value, value == value.roundToDouble() ? 0 : 2);

String action_label(Map<String, dynamic> action) {
  if (action['kind'] == 'split') {
    final to = action['new_rate'] as num, from = action['old_rate'] as num;
    return '${to < from ? 'Reverse split' : 'Split'} ${_rate(to)}-for-${_rate(from)}';
  }
  final amount = action['amount'] as num;
  // dividen kecil punya sampai 4 desimal; nol di ujungnya dibuang, tetapi sen tetap dua digit
  final per_share = '\$${number(amount, 4).replaceFirstMapped(RegExp(r'(\.\d\d)0+$'), (match) => match[1]!)} per share';
  return action['special'] == true ? 'Special dividend, $per_share' : per_share;
}

/// Dividen dan split satu saham: berikutnya, lalu yang terakhir.
class DividendSection extends StatelessWidget {
  const DividendSection(this.ticker, {super.key});

  final String ticker;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      skeleton: Skeleton.block(90),
      load: () async => await Api.get('/stocks/${Uri.encodeComponent(ticker)}/dividends') as Map<String, dynamic>,
      builder: (context, data) {
        final upcoming = data['upcoming'] as List, recent = data['recent'] as List;
        if (upcoming.isEmpty && recent.isEmpty) {
          return const WText('No dividends or splits in the past 13 months.', className: 'text-body text-muted');
        }
        final trailing = data['trailing_12m'] as num?, yield_12m = data['yield_12m'] as num?;
        Widget row(Map<String, dynamic> action, {bool next = false}) => WDiv(
              className: 'flex flex-row items-baseline gap-3',
              children: [
                WDiv(
                  className: 'w-[64px]',
                  child: WText(short_date(action['ex_date'] as String), className: 'text-body text-muted'),
                ),
                WDiv(
                  className: 'flex-1',
                  child: WText(action_label(action), className: 'text-body ${next ? 'font-medium ' : ''}text-ink'),
                ),
              ],
            );
        return WDiv(className: 'flex flex-col items-stretch gap-2', children: [
          if (trailing != null)
            WText(
              'Last 12 months: ${usd(trailing, 2)} per share${yield_12m == null ? '' : ', ${percent(yield_12m, 2)} of the price'}.',
              className: 'text-body text-ink',
            ),
          if (upcoming.isNotEmpty) ...[
            WText('Ex-dividend date: you must own the shares before this day', className: 'text-meta text-muted'),
            for (final action in upcoming) row(action as Map<String, dynamic>, next: true),
          ],
          if (recent.isNotEmpty) ...[
            WText('Earlier', className: 'text-meta text-muted'),
            for (final action in recent) row(action as Map<String, dynamic>),
          ],
        ]);
      },
    );
  }
}

/// Nilai portofolio (kas + saham pada harga tutup) tiap hari bursa sejak akun dibuat, paling lama setahun.
class EquityCurve extends StatelessWidget {
  const EquityCurve({super.key, this.refresh = 0});

  final int refresh;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      refresh: refresh,
      skeleton: Skeleton.block(190),
      load: Paper.equity,
      builder: (context, data) => EquityChart(data['points'] as List),
    );
  }
}

/// Grafik nilai portofolio untuk titik yang sudah dimuat; [from] dan [to] (hari ISO, termasuk) mempersempit rentangnya.
class EquityChart extends StatelessWidget {
  const EquityChart(this.points, {super.key, this.from, this.to, this.height = 170});

  final List<dynamic> points;
  final String? from;
  final String? to;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return const WText('Your portfolio chart starts after your first full trading day.', className: 'text-meta text-muted');
    }
    final shown = [
      for (final point in points)
        if ((from == null || (point['day'] as String).compareTo(from!) >= 0) && (to == null || (point['day'] as String).compareTo(to!) <= 0)) point
    ];
    if (shown.length < 2) return const WText('Pick a range with at least two trading days.', className: 'text-meta text-muted');
    return Chart(
      description: 'Portfolio value by trading day',
      height: height,
      x_labels: [for (final point in shown) date_label(point['day'] as String)],
      series: [Series('Portfolio', [for (final point in shown) (point['equity'] as num).toDouble()], primary_strong, width: 1.6)],
      format: thousands,
      bird: true,
      delta: (first, last) => percent((last - first).abs() / first, 2),
    );
  }
}

/// "$100K", "$99.8K": muat di sumbu grafik yang sempit; "$100,000" terpotong jadi dua baris.
String thousands(double value) {
  if (value.abs() < 1000) return usd(value, 0);
  return '\$${number(value / 1000, 1).replaceFirst(RegExp(r'\.0$'), '')}K';
}
