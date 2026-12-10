import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/skeleton.dart';
import 'movers.dart';

/// Judul kolom tabel saham; lebarnya harus sama dengan StockRow.
class StockHeader extends StatelessWidget {
  const StockHeader({super.key, required this.wide, this.show_sector = true});

  final bool wide;
  final bool show_sector;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall!;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: wide ? 12 : 6,
        children: [
          const SizedBox(width: 48),
          Expanded(flex: 4, child: Text('Symbol', style: style)),
          if (wide && show_sector) Expanded(flex: 3, child: Text('Sector', style: style)),
          if (wide)
            SizedBox(
              width: 90,
              child: Text('News, 8h', style: style, semanticsLabel: 'News score, last 8 hours'),
            ),
          Expanded(
            flex: wide ? 4 : 3,
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: Text('1 month', style: style)),
                SizedBox(
                  width: wide ? 92 : 68,
                  child: Text('Last', style: style, textAlign: TextAlign.right),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris pasar: bintang, logo, nama, sektor, sparkline, harga, perubahan.
class StockRow extends StatelessWidget {
  const StockRow(this.stock, {super.key, this.live, required this.wide, this.show_sector = true});

  final Map<String, dynamic> stock;
  final Map<String, dynamic>? live;
  final bool wide;
  final bool show_sector;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ticker = stock['ticker'] as String;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          spacing: wide ? 12 : 6,
          children: [
            WatchStar(ticker, size: 20),
            Expanded(
              flex: 4,
              child: Row(
                spacing: 10,
                children: [
                  StockLogo(ticker, size: 32),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ticker, style: text.titleMedium),
                        Text(
                          stock['name'] as String,
                          style: text.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (wide && show_sector) Expanded(flex: 3, child: Text(stock['sector'] as String, style: text.bodySmall)),
            if (wide)
              SizedBox(
                width: 90,
                child: live == null || live!['badge'] == 'no_news'
                    ? Text('–', style: text.bodySmall)
                    : SentimentText(live!['badge'] as String, value: live!['s_live'] as num?),
              ),
            Expanded(
              flex: wide ? 4 : 3,
              child: FutureBuilder<List<dynamic>>(
                future: Api.month_prices(ticker),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text('price failed to load', style: text.bodySmall, textAlign: TextAlign.right);
                  }
                  final closes = [for (final row in snapshot.data ?? const []) (row['close'] as num).toDouble()];
                  if (closes.length < 2) return snapshot.hasData ? const SizedBox(height: 32) : Skeleton.block(28);
                  final quote = Quote(ticker, closes, const [], true);
                  return LiveBuilder(
                    builder: (context) => Row(
                      spacing: 8,
                      children: [
                        // netral: tren 1 bulan tidak boleh berlawanan warna dengan perubahan harian di sebelahnya
                        Expanded(child: Sparkline(closes, muted, height: 28)),
                        SizedBox(
                          width: wide ? 92 : 68,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              FittedBox(child: Text(usd(quote.close), style: display_style(size_body))),
                              FittedBox(child: ChangeText(quote.change, size: size_meta)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<Map<String, dynamic>> load_live() async {
  final live = await Api.get('/stocks/live-sentiment');
  return {for (final item in live['items'] as List) item['ticker'] as String: item};
}

/// Daftar pasar dengan pencarian dan filter sektor.
class StocksPage extends StatefulWidget {
  const StocksPage({super.key});

  @override
  State<StocksPage> createState() => _StocksPageState();
}

class _StocksPageState extends State<StocksPage> {
  String? sector;
  var movers = false;

  Future<(List<dynamic>, Map<String, dynamic>)> load() async => (await Api.stocks(), await load_live());

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        const PageTitle('Markets'),
        Wrap(children: [
          TextTab('All stocks', selected: !movers, on_tap: () => setState(() => movers = false)),
          TextTab('Movers', selected: movers, on_tap: () => setState(() => movers = true)),
        ]),
        if (movers)
          const MoversBoards()
        else ...[
        FilterStrip([
          TextTab('All', selected: sector == null, on_tap: () => setState(() => sector = null)),
          for (final name in sector_names)
            TextTab(short_sector(name), selected: sector == name, on_tap: () => setState(() => sector = name)),
        ]),
        Loader<(List<dynamic>, Map<String, dynamic>)>(
          skeleton: Skeleton.rows(8),
          load: load,
          builder: (context, data) {
            final (stocks, live) = data;
            final matches = stocks.where((s) => sector == null || s['sector'] == sector).toList();
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${matches.length} stocks', style: Theme.of(context).textTheme.bodySmall),
                    StockHeader(wide: wide),
                    if (matches.isEmpty) const Text('No stocks in this sector. Pick "All".'),
                    for (final stock in matches) ...[
                      StockRow(
                        stock as Map<String, dynamic>,
                        live: live[stock['ticker']] as Map<String, dynamic>?,
                        wide: wide,
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
        ],
      ],
    );
  }
}
