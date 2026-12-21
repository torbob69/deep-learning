import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart' show WatchStar;
import 'browse.dart';
import 'stocks.dart';
import '../widgets/skeleton.dart';

class WatchlistPage extends StatefulWidget {
  const WatchlistPage({super.key});

  @override
  State<WatchlistPage> createState() => _WatchlistPageState();
}

class _WatchlistPageState extends State<WatchlistPage> {
  Future<(List<dynamic>, Map<String, dynamic>, List<dynamic>)> load() async {
    final stocks = await Api.stocks();
    return (stocks, await load_live(), await load_extra(stocks));
  }

  /// Saham yang diberi bintang di luar 50 inti, dengan close harian terakhir.
  Future<List<dynamic>> load_extra(List<dynamic> stocks) async {
    final known = {for (final stock in stocks) stock['ticker']};
    final extra = [for (final ticker in Api.watchlist.value) if (!known.contains(ticker)) ticker];
    if (extra.isEmpty) return const [];
    try {
      final data = await Api.get('/stocks/browse', {'tickers': extra.join(','), 'page_size': '50'}) as Map<String, dynamic>;
      for (final item in data['items'] as List) {
        Api.remember(item as Map<String, dynamic>);
      }
      return data['items'] as List;
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-1', children: [
      const PageTitle('Watchlist'),
      WText('Saved on this device only.', className: 'text-meta text-muted'),
      WDiv(
        className: 'pt-3',
        child: Loader<(List<dynamic>, Map<String, dynamic>, List<dynamic>)>(
          skeleton: Skeleton.rows(3),
          load: load,
          builder: (context, data) {
            final (stocks, live, extra) = data;
            return ValueListenableBuilder<List<String>>(
              valueListenable: Api.watchlist,
              builder: (context, list, _) => WDiv(
                className: 'flex flex-col items-stretch gap-8',
                children: [
                  list.isEmpty ? _empty(context) : _table(context, stocks, live, list, extra),
                  // posisinya tetap di kedua keadaan supaya tidak dimuat ulang saat saham pertama ditambah
                  _suggestions(list),
                ],
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _empty(BuildContext context) {
    return Panel(
      child: WDiv(
        className: 'w-full',
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 12,
          children: [
            WDiv(className: 'flex flex-col items-start gap-1', children: [
              WText('Your watchlist is empty', className: 'text-heading font-medium text-ink'),
              const Text('Tap the star next to any stock to follow it here.'),
            ]),
            FilledButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse all stocks')),
          ],
        ),
      ),
    );
  }

  Widget _table(BuildContext context, List<dynamic> stocks, Map<String, dynamic> live, List<String> list, List<dynamic> extra) {
    final watched = stocks.where((stock) => list.contains(stock['ticker'])).toList();
    final watched_extra = extra.where((stock) => list.contains(stock['ticker'])).toList();
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 760;
      return WDiv(className: 'flex flex-col items-stretch', children: [
        WDiv(className: 'flex flex-row items-center gap-3', children: [
          WDiv(
              className: 'flex-1',
              child: WText(
                  '${watched.length + watched_extra.length} ${watched.length + watched_extra.length == 1 ? 'stock' : 'stocks'}',
                  className: 'text-meta text-muted')),
          TextButton(
              onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse all stocks')),
        ]),
        StockHeader(wide: wide),
        for (final stock in watched) ...[
          StockRow(stock as Map<String, dynamic>,
              key: ValueKey(stock['ticker']), live: live[stock['ticker']] as Map<String, dynamic>?, wide: wide),
        ],
        if (watched_extra.isNotEmpty) ...[
          WDiv(className: 'pt-4 pb-1', child: WText('Other US stocks and ETFs, daily close', className: 'text-meta text-muted')),
          for (final stock in watched_extra) BrowseRow(stock as Map<String, dynamic>, key: ValueKey(stock['ticker'])),
        ],
      ]);
    });
  }

  /// Saran diambil dari data: saham yang paling banyak diberitakan.
  Widget _suggestions(List<String> list) {
    return Loader<dynamic>(
      skeleton: Skeleton.rows(4),
      load: () => Api.get('/sectors/today'),
      builder: (context, data) {
        final covered = (data['most_covered'] as List).where((stock) => !list.contains(stock['ticker'])).toList();
        if (covered.isEmpty) return const SizedBox.shrink();
        return Panel(
          title: 'Most covered',
          subtitle: date_label(data['day'] as String?),
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            return WDiv(className: 'flex flex-col items-stretch', children: [
              if (wide) ...[
                WDiv(
                  className: 'pb-2',
                  child: _cells(
                    wide: true,
                    symbol: WText('Symbol', className: 'text-meta font-medium text-muted'),
                    sector: WText('Sector', className: 'text-meta font-medium text-muted'),
                    count: WText('Articles', className: 'text-meta font-medium text-muted text-right'),
                    news_score: WText('News score', className: 'text-meta font-medium text-muted text-right'),
                    action: const SizedBox.shrink(),
                  ),
                ),
              ],
              for (final stock in covered) ...[
                _suggestion(context, stock as Map<String, dynamic>, wide),
              ],
            ]);
          }),
        );
      },
    );
  }

  Widget _suggestion(BuildContext context, Map<String, dynamic> stock, bool wide) {
    final figure = Theme.of(context).textTheme.labelLarge!.copyWith(fontFeatures: tabular);
    final ticker = stock['ticker'] as String;
    final info = Api.directory[ticker];
    final count = stock['n'] as num;
    final s = stock['s'] as num?;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: WDiv(
        className: 'py-2',
        child: _cells(
          wide: wide,
          symbol: WDiv(className: 'flex flex-row items-center gap-3', children: [
            StockLogo(ticker, size: 32),
            WDiv(
              className: 'flex-1 flex flex-col items-start',
              children: [
                WText(ticker, className: 'text-body font-medium text-ink'),
                // di layar sempit kolom jumlah berita tidak muat, jadi pindah ke bawah ticker
                WText(wide ? (info?['name'] as String? ?? '') : articles(count), className: 'text-meta text-muted truncate'),
              ],
            ),
          ]),
          sector: WText(info?['sector'] as String? ?? '', className: 'text-meta text-muted'),
          count: Text('$count', style: figure, textAlign: TextAlign.right),
          news_score: Text(s == null ? '–' : score(s), style: figure, textAlign: TextAlign.right),
          action: Align(alignment: Alignment.centerRight, child: WatchStar(ticker, size: 20)),
        ),
      ),
    );
  }

  Widget _cells(
      {required bool wide,
      required Widget symbol,
      required Widget sector,
      required Widget count,
      required Widget news_score,
      required Widget action}) {
    return WDiv(className: 'flex flex-row items-center gap-3', children: [
      WDiv(className: 'flex-4', child: symbol),
      if (wide) ...[
        WDiv(className: 'flex-3', child: sector),
        WDiv(className: 'w-[90px]', child: count),
        WDiv(className: 'w-[90px]', child: news_score),
      ],
      WDiv(className: 'w-12', child: action),
    ]);
  }
}
