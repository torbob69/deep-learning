import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/market.dart';
import '../widgets/pulse.dart';
import '../widgets/skeleton.dart';

// urutan menurut skor sentimen; kuncinya dipakai filter_news
const sort_names = {'latest': 'Latest', 'low': 'Ascending', 'high': 'Descending'};

/// `sentiment` null berarti semua. Urutan 'latest' memakai urutan dari server.
List<dynamic> filter_news(List<dynamic> items, String? sentiment, String sort) {
  final matches = [
    for (final (index, item) in items.indexed)
      if (sentiment == null || item['label'] == sentiment) (index, item),
  ];
  if (sort != 'latest') {
    matches.sort((a, b) {
      final first = a.$2['score'] as num? ?? 0;
      final second = b.$2['score'] as num? ?? 0;
      final order = sort == 'high' ? second.compareTo(first) : first.compareTo(second);
      // List.sort tidak stabil: skor sama tetap yang terbaru dulu
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  }
  return [for (final match in matches) match.$2];
}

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
  String? sentiment;
  var sort = 'latest';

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
      Loader<Map<String, dynamic>>(
          refresh: refresh, load: load_sectors, builder: _sectors, skeleton: Skeleton.block(81)),
      LayoutBuilder(builder: (context, constraints) {
        final stream = _stream(context);
        final aside = Loader<Map<String, dynamic>>(
            refresh: refresh, load: load_sectors, builder: _aside, skeleton: Skeleton.block(280));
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
      // judul dan tombol sama-sama setinggi 48, supaya judul tidak bergeser saat "show all" muncul
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          SizedBox(
            height: 48,
            child: Align(
              widthFactor: 1,
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Semantics(header: true, child: Text('Sector sentiment', style: text.titleLarge)),
                Text(short_date(data['day'] as String?), style: text.bodySmall),
              ]),
            ),
          ),
          if (sector != null)
            SizedBox(
              height: 48,
              child: TextButton.icon(
                  onPressed: () => setState(() => sector = null),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text('$sector · show all')),
            ),
        ],
      ),
      SectorHeatmap(sectors, selected: sector, on_select: toggle, compact: true),
    ]);
  }

  Widget _stream(BuildContext context) {
    return Loader<dynamic>(
      key: ValueKey(sector),
      refresh: refresh,
      load: load_news,
      builder: _headlines,
      skeleton: Skeleton.news(),
    );
  }

  Widget _headlines(BuildContext context, dynamic data) {
    final text = Theme.of(context).textTheme;
    final items = data['items'] as List;
    final matches = filter_news(items, sentiment, sort);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Tooltip(
        message: 'Sentiment day ${date_label(data['sentiment_day'] as String?)}',
        child: Text('Updated ${time_wib(data['updated_at'] as String?)}', style: text.bodySmall),
      ),
      const SizedBox(height: 4),
      if (items.isNotEmpty) _controls(),
      if (items.isNotEmpty && matches.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Text('No $sentiment headlines${sector == null ? '' : ' in $sector'} for this day.'),
            TextButton(onPressed: () => setState(() => sentiment = null), child: const Text('Show all sentiments')),
          ]),
        )
      else
        // key: pilihan baru mulai lagi dari 20 berita pertama
        NewsList(matches, key: ValueKey('$sentiment-$sort'), feature_first: sort == 'latest'),
    ]);
  }

  Widget _controls() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Semantics(
          container: true,
          label: 'Filter by sentiment',
          child: Wrap(children: [
            for (final option in [null, 'positive', 'neutral', 'negative'])
              TextTab(option == null ? 'All' : sentiment_labels[option]!,
                  selected: sentiment == option, on_tap: () => setState(() => sentiment = option)),
          ]),
        ),
        MenuAnchor(
          // latar menu dikosongkan; permukaan kacanya digambar sendiri supaya isi di belakangnya terburamkan
          style: const MenuStyle(
            backgroundColor: WidgetStatePropertyAll(Colors.transparent),
            surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
            shadowColor: WidgetStatePropertyAll(Colors.transparent),
            side: WidgetStatePropertyAll(BorderSide.none),
            padding: WidgetStatePropertyAll(EdgeInsets.zero),
          ),
          menuChildren: [_sort_menu()],
          builder: (context, menu, _) => TextButton.icon(
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_drop_down, size: 18),
              label: Text('Sort: ${sort_names[sort]}')),
        ),
      ],
    );
  }

  /// Kaca yang sama dengan saran pencarian.
  Widget _sort_menu() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Material(
          color: surface.withValues(alpha: 0.62),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius), side: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: IntrinsicWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final entry in sort_names.entries)
                  Semantics(
                    selected: sort == entry.key,
                    child: MenuItemButton(
                      style: MenuItemButton.styleFrom(
                          foregroundColor: sort == entry.key ? primary_strong : ink, minimumSize: const Size(160, 40)),
                      onPressed: () => setState(() => sort = entry.key),
                      child: Text(entry.value),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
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
            skeleton: Skeleton.rows(5),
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
