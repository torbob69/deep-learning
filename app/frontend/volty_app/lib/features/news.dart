import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/market.dart';
import '../widgets/pulse.dart';

/// Dua kolom: stream berita (utama) di kiri; pasar, sektor, dan daftar saham di kanan.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  StreamSubscription<dynamic>? subscription;
  var refresh = 0;
  String? sector;

  @override
  void initState() {
    super.initState();
    subscription = Api.events(['news', 'forecast']).listen((event) {
      if (event['type'] == 'forecast.updated') Api.clear_market_cache();
      setState(() => refresh++);
    });
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> load_sectors() async {
    await Api.stocks();
    return await Api.get('/sectors/today') as Map<String, dynamic>;
  }

  Future<dynamic> load_news() async {
    await Api.stocks();
    return Api.get('/news/today', {'sector': ?sector});
  }

  void toggle(String name) => setState(() => sector = sector == name ? null : name);

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
      const PageTitle('Today’s News'),
      // filter di atas dan hasilnya langsung di bawahnya, tanpa bolak-balik menggulir
      Loader<Map<String, dynamic>>(refresh: refresh, load: load_sectors, builder: _sectors),
      LayoutBuilder(builder: (context, constraints) {
        final stream = _stream(context);
        final aside = Loader<Map<String, dynamic>>(refresh: refresh, load: load_sectors, builder: _aside);
        if (constraints.maxWidth < 900) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [stream, aside]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 32, children: [
          Expanded(flex: 11, child: stream),
          Expanded(flex: 9, child: aside),
        ]);
      }),
    ]);
  }

  Widget _sectors(BuildContext context, Map<String, dynamic> data) {
    final sectors = data['sectors'] as List;
    if (sectors.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      ConstrainedBox(
        // tinggi tetap, supaya tombol "show all" tidak mendorong petak saat muncul
        constraints: const BoxConstraints(minHeight: 40),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Semantics(header: true, child: Text('Sector sentiment', style: text.titleLarge)),
              Text('${short_date(data['day'] as String?)} · tap to filter · violet positive, dark negative',
                  style: text.bodySmall),
            ]),
            if (sector != null)
              TextButton.icon(
                  onPressed: () => setState(() => sector = null),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text('$sector · show all')),
          ],
        ),
      ),
      SectorHeatmap(sectors, selected: sector, on_select: toggle, compact: true),
    ]);
  }

  Widget _stream(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Loader<dynamic>(
      key: ValueKey(sector),
      refresh: refresh,
      load: load_news,
      builder: (context, data) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Tooltip(
          message: 'Sentiment day ${date_label(data['sentiment_day'] as String?)}',
          child: Text('${sector ?? 'All sectors'} · updated ${time_wib(data['updated_at'] as String?)}', style: text.bodySmall),
        ),
        const SizedBox(height: 4),
        NewsList(data['items'] as List, feature_first: true),
      ]),
    );
  }

  Widget _aside(BuildContext context, Map<String, dynamic> data) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
      MarketPulse(refresh: refresh),
      _StockBox(refresh, data['most_covered'] as List),
    ]);
  }
}

/// Satu panel daftar saham dengan tab, menggantikan lima daftar terpisah.
class _StockBox extends StatefulWidget {
  const _StockBox(this.refresh, this.covered);

  final int refresh;
  final List<dynamic> covered;

  @override
  State<_StockBox> createState() => _StockBoxState();
}

class _StockBoxState extends State<_StockBox> {
  static const tabs = ['Gainers', 'Losers', 'Volatile', 'Covered', 'Watchlist'];
  var tab = 0;

  Future<List<Widget>> load() async {
    await Api.stocks();
    if (tab == 2) {
      return [
        for (final (ticker, sigma, level) in (await load_volatility()).take(8))
          CompactStock(ticker,
              value: Text(percent(sigma, 2), style: display_style(size_body)),
              note: level == null ? '' : '$level vs 1 year'),
      ];
    }
    if (tab == 3) {
      return [
        for (final (index, stock) in widget.covered.indexed)
          CompactStock(stock['ticker'] as String,
              rank: index + 1,
              value: Text(score(stock['s'] as num), style: display_style(size_body)),
              note: articles(stock['n'] as num)),
      ];
    }
    if (tab == 4) {
      final quotes = await load_quotes();
      return [
        for (final quote in quotes)
          if (Api.watchlist.value.contains(quote.ticker))
            CompactStock(quote.ticker, value: ChangeText(quote.change), note: usd(quote.close)),
      ];
    }
    final sorted = [...await load_quotes()]..sort((a, b) => b.change.compareTo(a.change));
    return [
      for (final quote in (tab == 0 ? sorted : sorted.reversed).take(8))
        CompactStock(quote.ticker, value: ChangeText(quote.change), note: usd(quote.close)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Stocks',
      child: ValueListenableBuilder<List<String>>(
        valueListenable: Api.watchlist,
        builder: (context, watched, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(children: [
            for (final (index, name) in tabs.indexed)
              TextTab(name, selected: tab == index, on_tap: () => setState(() => tab = index)),
          ]),
          Loader<List<Widget>>(
            key: ValueKey('$tab-${tab == 4 ? watched.join() : ''}'),
            refresh: widget.refresh,
            load: load,
            builder: (context, rows) => rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(tab == 4 ? 'Star a stock to keep it here.' : 'Nothing to show yet.'))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: () => Navigator.pushNamed(context, tab == 4 ? '/watchlist' : '/movers'),
                child: const Text('See all')),
          ),
        ]),
      ),
    );
  }
}
