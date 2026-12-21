import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart' show WatchStar;
import '../widgets/pager.dart';
import '../widgets/skeleton.dart';
import '../widgets/solar_icon.dart';

const browse_page_size = 25;

/// Satu baris saham atau ETF dari /stocks/browse: harga dan perubahan memakai close harian.
class BrowseRow extends StatelessWidget {
  const BrowseRow(this.item, {super.key});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final ticker = item['ticker'] as String;
    final close = item['close'] as num?, change = item['change'] as num?;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: WDiv(
        className: 'flex flex-row items-center gap-3 py-2',
        children: [
          WatchStar(ticker, size: 20),
          StockLogo(ticker, size: 32),
          WDiv(
            className: 'flex-1 flex flex-col items-start',
            children: [
              WDiv(className: 'flex flex-row items-center gap-2', children: [
                WText(ticker, className: 'text-body font-medium text-ink'),
                if (item['kind'] == 'etf') WText('ETF', className: 'text-meta text-muted'),
              ]),
              WText(item['name'] as String, className: 'text-meta text-muted truncate'),
            ],
          ),
          WDiv(className: 'flex flex-col items-end', children: [
            WText(close == null ? '–' : usd(close), className: 'text-body text-ink'),
            if (change != null) ChangeText(change),
          ]),
        ],
      ),
    );
  }
}

/// Semua saham dan ETF AS yang tersedia: cari, saring jenisnya, lalu halaman demi halaman.
class BrowseTab extends StatefulWidget {
  const BrowseTab({super.key});

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> {
  final controller = TextEditingController();
  Timer? debounce;
  String? kind;
  var query = '';
  var page = 0;
  var refresh = 0;

  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    super.dispose();
  }

  void search(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        query = value.trim();
        page = 0;
        refresh++;
      });
    });
  }

  void choose(String? next) => setState(() {
        kind = next;
        page = 0;
        refresh++;
      });

  void go(int next) => setState(() {
        page = next;
        refresh++;
      });

  Future<Map<String, dynamic>> load() async {
    final data = await Api.get('/stocks/browse', {
      if (query.isNotEmpty) 'q': query,
      'kind': ?kind,
      'page': '${page + 1}',
      'page_size': '$browse_page_size',
    }) as Map<String, dynamic>;
    for (final item in data['items'] as List) {
      Api.remember(item as Map<String, dynamic>);
    }
    return data;
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-3', children: [
      Semantics(
        label: 'Search stocks and ETFs',
        child: TextField(
          controller: controller,
          onChanged: search,
          decoration: const InputDecoration(
            hintText: 'Search by symbol or company, e.g. SPY or Costco',
            prefixIcon: SolarIcon('magnifier', size: 18, color: muted),
          ),
        ),
      ),
      Wrap(children: [
        TextTab('All', selected: kind == null, on_tap: () => choose(null)),
        TextTab('Stocks', selected: kind == 'stock', on_tap: () => choose('stock')),
        TextTab('ETFs', selected: kind == 'etf', on_tap: () => choose('etf')),
      ]),
      Loader<Map<String, dynamic>>(
        refresh: refresh,
        skeleton: Skeleton.rows(8),
        load: load,
        builder: (context, data) {
          final items = data['items'] as List, total = data['total'] as int;
          if (items.isEmpty) {
            return const WText('No match. Try a symbol such as SPY, or part of a company name.', className: 'text-body text-muted');
          }
          return WDiv(className: 'flex flex-col items-stretch', children: [
            WText('$total ${total == 1 ? 'result' : 'results'}', className: 'text-meta text-muted'),
            for (final item in items) BrowseRow(item as Map<String, dynamic>, key: ValueKey(item['ticker'])),
            Pager(total: total, page: page, page_size: browse_page_size, on_page: go),
            WText('Prices are the latest daily close. Open a stock for live IEX prices.', className: 'text-meta text-muted'),
          ]);
        },
      ),
    ]);
  }
}
