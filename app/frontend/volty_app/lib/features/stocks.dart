import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/skeleton.dart';
import '../widgets/stock_extras.dart';
import 'browse.dart';
import 'movers.dart';

/// Judul kolom tabel saham; lebarnya harus sama dengan StockRow.
class StockHeader extends StatelessWidget {
  const StockHeader({super.key, required this.wide, this.show_sector = true});

  final bool wide;
  final bool show_sector;

  @override
  Widget build(BuildContext context) {
    const label = 'text-meta font-medium text-muted';
    return WDiv(
      className: wide ? 'flex flex-row items-center gap-3 py-2' : 'flex flex-row items-center gap-1.5 py-2',
      children: [
        WDiv(className: 'w-12'),
        WDiv(className: 'flex-4', child: WText('Symbol', className: label)),
        if (wide && show_sector) WDiv(className: 'flex-3', child: WText('Sector', className: label)),
        if (wide)
          WDiv(
            className: 'w-[90px]',
            child: WText('News, 8h', className: label, semanticsLabel: 'News score, last 8 hours'),
          ),
        WDiv(
          className: wide ? 'flex-4 flex flex-row items-center gap-2' : 'flex-3 flex flex-row items-center gap-2',
          children: [
            WDiv(className: 'flex-1', child: WText(wide ? '1 month' : '1M', className: label, semanticsLabel: '1 month')),
            WDiv(
              className: wide ? 'w-[92px]' : 'w-[68px]',
              child: WText('Last', className: 'text-meta font-medium text-muted text-right'),
            ),
          ],
        ),
      ],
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
    final ticker = stock['ticker'] as String;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: WDiv(
        className: wide ? 'flex flex-row items-center gap-3 py-2' : 'flex flex-row items-center gap-1.5 py-2',
        children: [
          WatchStar(ticker, size: 20),
          WDiv(
            className: 'flex-4 flex flex-row items-center gap-2.5',
            children: [
              StockLogo(ticker, size: 32),
              WDiv(
                className: 'flex-1 flex flex-col items-start',
                children: [
                  WText(ticker, className: 'text-body font-medium text-ink'),
                  WText(stock['name'] as String, className: 'text-meta text-muted truncate'),
                ],
              ),
            ],
          ),
          if (wide && show_sector)
            WDiv(className: 'flex-3', child: WText(stock['sector'] as String, className: 'text-meta text-muted')),
          if (wide)
            WDiv(
              className: 'w-[90px]',
              child: live == null || live!['badge'] == 'no_news'
                  ? WText('–', className: 'text-meta text-muted')
                  : SentimentText(live!['badge'] as String, value: live!['s_live'] as num?),
            ),
          WDiv(
            className: wide ? 'flex-4' : 'flex-3',
            child: FutureBuilder<List<dynamic>>(
              future: Api.month_prices(ticker),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return WText('price failed to load', className: 'text-meta text-muted text-right');
                }
                final closes = [for (final row in snapshot.data ?? const []) (row['close'] as num).toDouble()];
                if (closes.length < 2) return snapshot.hasData ? WDiv(className: 'h-8') : Skeleton.block(28);
                final quote = Quote(ticker, closes, const [], true);
                return LiveBuilder(
                  builder: (context) => WDiv(
                    className: 'flex flex-row items-center gap-2',
                    children: [
                      // netral: tren 1 bulan tidak boleh berlawanan warna dengan perubahan harian di sebelahnya
                      WDiv(className: 'flex-1', child: Sparkline(closes, muted, height: 28)),
                      WDiv(
                        className: wide ? 'w-[92px] flex flex-col items-end' : 'w-[68px] flex flex-col items-end',
                        children: [
                          FittedBox(child: Text(usd(quote.close), style: display_style(size_body))),
                          FittedBox(child: ChangeText(quote.change, size: size_meta)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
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
  var view = 'all';

  Future<(List<dynamic>, Map<String, dynamic>)> load() async => (await Api.stocks(), await load_live());

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'flex flex-col items-stretch gap-4',
      children: [
        const PageTitle('Markets'),
        Wrap(children: [
          TextTab('All stocks', selected: view == 'all', on_tap: () => setState(() => view = 'all')),
          TextTab('Explore', selected: view == 'explore', on_tap: () => setState(() => view = 'explore')),
          TextTab('Movers', selected: view == 'movers', on_tap: () => setState(() => view = 'movers')),
          TextTab('Dividends', selected: view == 'dividends', on_tap: () => setState(() => view = 'dividends')),
        ]),
        if (view == 'explore')
          const BrowseTab()
        else if (view == 'movers')
          const MoversBoards()
        else if (view == 'dividends')
          const Panel(title: 'Upcoming ex-dividend dates', subtitle: 'Next 30 days, the 50 featured stocks', child: DividendCalendar())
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
                return WDiv(
                  className: 'flex flex-col items-stretch',
                  children: [
                    WText('${matches.length} stocks', className: 'text-meta text-muted'),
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
