import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import 'stocks.dart';

class WatchlistPage extends StatefulWidget {
  const WatchlistPage({super.key});

  @override
  State<WatchlistPage> createState() => _WatchlistPageState();
}

class _WatchlistPageState extends State<WatchlistPage> {
  Future<(List<dynamic>, Map<String, dynamic>)> load() async => (await Api.stocks(), await load_live());

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
      const PageTitle('Watchlist'),
      Text('Saved on this device only.', style: Theme.of(context).textTheme.bodySmall),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Loader<(List<dynamic>, Map<String, dynamic>)>(
          load: load,
          builder: (context, data) {
            final (stocks, live) = data;
            return ValueListenableBuilder<List<String>>(
              valueListenable: Api.watchlist,
              builder: (context, list, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 32,
                children: [
                  list.isEmpty ? _empty(context) : _table(context, stocks, live, list),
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
    final text = Theme.of(context).textTheme;
    return Panel(
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
              Text('Your watchlist is empty', style: text.titleLarge),
              const Text('Tap the star next to any stock to follow it here.'),
            ]),
            FilledButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse all stocks')),
          ],
        ),
      ),
    );
  }

  Widget _table(BuildContext context, List<dynamic> stocks, Map<String, dynamic> live, List<String> list) {
    final watched = stocks.where((stock) => list.contains(stock['ticker'])).toList();
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 760;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(spacing: 12, children: [
          Expanded(
              child: Text('${watched.length} ${watched.length == 1 ? 'stock' : 'stocks'}',
                  style: Theme.of(context).textTheme.bodySmall)),
          TextButton(
              onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse all stocks')),
        ]),
        StockHeader(wide: wide),
        for (final stock in watched) ...[
          StockRow(stock as Map<String, dynamic>,
              key: ValueKey(stock['ticker']), live: live[stock['ticker']] as Map<String, dynamic>?, wide: wide),
          const Divider(height: 1),
        ],
      ]);
    });
  }

  /// Saran diambil dari data: saham yang paling banyak diberitakan.
  Widget _suggestions(List<String> list) {
    return Loader<dynamic>(
      load: () => Api.get('/sectors/today'),
      builder: (context, data) {
        final covered = (data['most_covered'] as List).where((stock) => !list.contains(stock['ticker'])).toList();
        if (covered.isEmpty) return const SizedBox.shrink();
        return Panel(
          title: 'Most covered',
          subtitle: date_label(data['day'] as String?),
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final label = Theme.of(context).textTheme.labelSmall!;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (wide) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _cells(
                    wide: true,
                    symbol: Text('Symbol', style: label),
                    sector: Text('Sector', style: label),
                    count: Text('Articles', style: label, textAlign: TextAlign.right),
                    news_score: Text('News score', style: label, textAlign: TextAlign.right),
                    action: const SizedBox.shrink(),
                  ),
                ),
                const Divider(height: 1),
              ],
              for (final stock in covered) ...[
                _suggestion(context, stock as Map<String, dynamic>, wide),
                const Divider(height: 1),
              ],
            ]);
          }),
        );
      },
    );
  }

  Widget _suggestion(BuildContext context, Map<String, dynamic> stock, bool wide) {
    final text = Theme.of(context).textTheme;
    final figure = text.labelLarge!.copyWith(fontFeatures: tabular);
    final ticker = stock['ticker'] as String;
    final info = Api.directory[ticker];
    final count = stock['n'] as num;
    final s = stock['s'] as num?;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _cells(
          wide: wide,
          symbol: Row(spacing: 12, children: [
            StockLogo(ticker, size: 32),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ticker, style: text.titleMedium),
                // di layar sempit kolom jumlah berita tidak muat, jadi pindah ke bawah ticker
                Text(wide ? (info?['name'] as String? ?? '') : articles(count),
                    style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
          sector: Text(info?['sector'] as String? ?? '', style: text.bodySmall),
          count: Text('$count', style: figure, textAlign: TextAlign.right),
          news_score: Text(s == null ? '–' : score(s), style: figure, textAlign: TextAlign.right),
          action: Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => Api.toggle_watch(ticker), child: Text('Add $ticker')),
          ),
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
    return Row(spacing: 12, children: [
      Expanded(flex: 4, child: symbol),
      if (wide) ...[
        Expanded(flex: 3, child: sector),
        SizedBox(width: 90, child: count),
        SizedBox(width: 90, child: news_score),
      ],
      SizedBox(width: 120, child: action),
    ]);
  }
}
