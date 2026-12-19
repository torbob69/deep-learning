import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/auth.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import '../widgets/allocation_donut.dart';
import '../widgets/common.dart';
import '../widgets/history.dart';
import '../widgets/label_value.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/pager.dart';
import '../widgets/pulse.dart';
import '../widgets/skeleton.dart';
import '../widgets/waiting_orders.dart';
import '../widgets/solar_icon.dart';

/// Nilai akun latihan dengan harga live yang sedang berjalan; harga server dipakai kalau saham belum punya harga live.
class Portfolio {
  Portfolio(this.account) {
    final live = LivePrices.quotes.value;
    for (final position in account['positions'] as List) {
      final ticker = position['ticker'] as String;
      final price = live[ticker]?.price ?? (position['price'] as num).toDouble();
      prices[ticker] = price;
      invested += price * (position['qty'] as num);
    }
  }

  final Map<String, dynamic> account;
  final prices = <String, double>{};
  var invested = 0.0;

  List<dynamic> get positions => account['positions'] as List;
  double get cash => (account['cash'] as num).toDouble();
  double get initial => (account['initial_cash'] as num).toDouble();
  double get equity => cash + invested;
  double get pnl => equity - initial;
  bool get market_open => account['market_open'] == true;
}

const wide_width = 900.0;
const column_gap = 56.0;
// the hero lives in the left column, so figures and donut sit side by side from this width
const hero_side_by_side = 570.0;
const hero_gap = 32.0;
const hero_total_size = 40.0;
const hero_label_size = 15.0;
const hero_change_size = 17.0;
const hero_figures_width = 264.0;
const hero_max_width = 820.0;
const allocation_max_width = 520.0;
const allocation_max_donut = 220.0;

// the Portfolio panel reads larger than the type tokens; only this panel uses these sizes
const panel_primary_size = 20.0;
const panel_body_size = 16.0;
const panel_meta_size = 14.0;

// every list shows five rows per page and reserves their height, so short pages leave the space empty
const position_row_height_wide = 60.0;
const position_row_height_narrow = 76.0;
const watchlist_row_height = 60.0;
const positions_wide_width = 800.0;

Widget _fixed_row(Widget line, double height) => WDiv(className: 'px-3', child: SizedBox(height: height, child: Center(child: line)));

TextStyle _panel_style(double size, {FontWeight weight = FontWeight.w400, Color color = ink}) =>
    display_style(size, weight: weight, color: color, height: 1.4);

String signed_usd(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

/// Beranda seperti aplikasi broker: total portofolio, aksi cepat, posisi, lalu kartu kecil yang membuka halaman lain.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StreamSubscription<dynamic>? subscription;
  String? watching;
  StreamSubscription<dynamic>? market_subscription;
  var refresh = 0;
  var market_refresh = 0;
  var show_watchlist = false;
  var sub_tab = 'Positions';
  var positions_page = 0;
  var waiting_page = 0;
  var history_page = 0;
  var watchlist_page = 0;

  @override
  void dispose() {
    Auth.instance.user.removeListener(reload);
    subscription?.cancel();
    market_subscription?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Auth.instance.user.addListener(reload);
    market_subscription = Api.events(['news', 'forecast']).listen((event) {
      if (event['type'] == 'forecast.updated') Api.clear_market_cache();
      setState(() => market_refresh++);
    });
  }

  /// Berlangganan token akun (acak, tanpa data akun di dalamnya); setiap sinyal memuat ulang lewat REST.
  void watch(String? token) {
    if (token == null || token == watching) return;
    watching = token;
    subscription?.cancel();
    subscription = Api.events(['account:$token']).listen((_) => reload());
  }

  void reload() {
    if (mounted) setState(() => refresh++);
  }

  Future<Map<String, dynamic>> load() async {
    await Api.stocks();
    final List<dynamic> data;
    try {
      data = await Future.wait<dynamic>([Paper.account(), Paper.orders(), Paper.trades()]);
    } on ApiError catch (error) {
      // akun perangkat sudah diklaim dan belum masuk: tampilkan sisa beranda tanpa portofolio
      if (error.status != 401) rethrow;
      return {'account': null, 'orders': const [], 'trades': const []};
    }
    watch((data[0] as Map<String, dynamic>)['notify'] as String?);
    return {'account': data[0], 'orders': data[1], 'trades': data[2]};
  }

  @override
  Widget build(BuildContext context) {
    final actions = TitleActions.of(context);
    return Loader<Map<String, dynamic>>(
      refresh: refresh,
      skeleton: Skeleton.block(260),
      load: load,
      builder: (context, data) => _dashboard(context, data, label: _label(actions)),
    );
  }

  /// Tidak ada judul halaman: "Total portfolio" membuka layar, dan di HP tombol cari menempel di baris ini.
  Widget _label(TitleActions? actions) => WDiv(className: 'flex items-center gap-2 w-full', children: [
        WDiv(className: 'flex-1', child: Text('Total portfolio', style: _panel_style(hero_label_size, color: muted))),
        if (actions != null) actions.search,
      ]);

  Widget _dashboard(BuildContext context, Map<String, dynamic> data, {required Widget label}) {
    final account = data['account'] as Map<String, dynamic>?;
    if (account == null) return _signed_out(context, label);
    final open = (data['orders'] as List).where((order) => order['status'] == 'open').toList();
    final trades = data['trades'] as List;
    final hero = LiveBuilder(builder: (context) => _hero(context, Portfolio(account), label));
    final portfolio = LiveBuilder(builder: (context) => _portfolio(context, Portfolio(account), open, trades, data['orders'] as List));
    final sector = _SectorCard(refresh: market_refresh);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < wide_width) {
        return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
          hero,
          portfolio,
          const _MarketsCard(),
          sector,
          MarketTrend(refresh: market_refresh),
          SentimentTrend(refresh: market_refresh),
          _LatestNewsCard(refresh: market_refresh),
        ]);
      }
      // Dua kolom yang berdiri sendiri: hero ada di kolom kiri, jadi tinggi kartu di kanan tidak menahan jarak
      // di atas Portfolio.
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 3,
          child: WDiv(className: 'flex flex-col items-stretch gap-4', children: [
            hero,
            portfolio,
            const _MarketsCard(),
          ]),
        ),
        const SizedBox(width: column_gap),
        Expanded(
          flex: 2,
          child: WDiv(className: 'flex flex-col items-stretch gap-4', children: [
            sector,
            MarketTrend(refresh: market_refresh),
            SentimentTrend(refresh: market_refresh),
            _LatestNewsCard(refresh: market_refresh),
          ]),
        ),
      ]);
    });
  }

  Widget _signed_out(BuildContext context, Widget label) {
    final markets = WDiv(className: 'flex flex-col items-stretch gap-4', children: [
      WDiv(className: 'flex flex-col items-start gap-1', children: [
        label,
        const WText('Sign in to see your practice portfolio.', className: 'font-sans text-body text-ink'),
        TextButton(onPressed: () => Navigator.pushNamed(context, '/sign-in'), child: const Text('Sign in')),
      ]),
      const _MarketsCard(),
      Panel(
        title: 'Watchlist',
        child: _WatchlistTab(page: watchlist_page, on_page: (page) => setState(() => watchlist_page = page)),
      ),
    ]);
    final side = WDiv(className: 'flex flex-col items-stretch gap-4', children: [
      _SectorCard(refresh: market_refresh),
      MarketTrend(refresh: market_refresh),
      SentimentTrend(refresh: market_refresh),
      _LatestNewsCard(refresh: market_refresh),
    ]);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < wide_width) {
        return WDiv(className: 'flex flex-col items-stretch gap-4', children: [markets, side]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 3, child: markets),
        const SizedBox(width: column_gap),
        Expanded(flex: 2, child: side),
      ]);
    });
  }

  Widget _hero(BuildContext context, Portfolio portfolio, Widget label) {
    final text = Theme.of(context).textTheme;
    final up = portfolio.pnl >= 0;
    final change = Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
      Text(
        '${up ? '↑' : '↓'} ${signed_usd(portfolio.pnl)} (${percent((portfolio.pnl / portfolio.initial).abs(), 2)})',
        style: display_style(hero_change_size, weight: FontWeight.w500, color: up ? gain_text : loss_text),
      ),
      Text('since the start', style: text.bodySmall!.copyWith(fontSize: panel_meta_size)),
    ]);
    final note = LivePrices.note();
    final note_parts = note.split(', ');
    final status = [
      ('Invested', usd(portfolio.invested)),
      ('Market status', portfolio.market_open ? 'Open' : 'Closed'),
      if (note_parts.length == 3) ('Last session', note_parts[1].replaceFirst('last session ', '')),
      if (note_parts.length >= 2) ('Prices', '${note_parts.first}, ${note_parts.last}'),
    ];
    Widget build_figures({required bool full}) => WDiv(className: 'flex flex-col items-start gap-1', children: [
      label,
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(usd(portfolio.equity), style: display_style(hero_total_size, weight: FontWeight.w400, height: 1.15)),
      ),
      change,
      Text('Active balance ${usd(portfolio.cash)}', style: _panel_style(hero_label_size, color: muted)),
      WDiv(className: 'h-3'),
      SizedBox(width: full ? double.infinity : hero_figures_width, child: LabelValue(status, size: panel_meta_size)),
    ]);
    final figures = build_figures(full: false);
    if (portfolio.positions.isEmpty) return figures;
    final allocation = Allocation(allocation_slices(portfolio), max_donut: allocation_max_donut);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < hero_side_by_side) {
        return WDiv(className: 'flex flex-col items-stretch gap-6', children: [build_figures(full: true), allocation]);
      }
      return Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: hero_max_width),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(width: hero_figures_width, child: figures),
            const SizedBox(width: hero_gap),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: allocation_max_width), child: allocation),
              ),
            ),
          ]),
        ),
      );
    });
  }

  /// Dua tab utama, Portfolio dan Watchlist. Portfolio berisi sub-tab Positions, order menunggu, dan History bila ada.
  Widget _portfolio(BuildContext context, Portfolio portfolio, List<dynamic> open, List<dynamic> trades, List<dynamic> orders) {
    final history = history_entries(trades, orders).isNotEmpty;
    final names = ['Positions', if (open.isNotEmpty || sub_tab == 'Waiting orders') 'Waiting orders', if (history) 'History'];
    final current = names.contains(sub_tab) ? sub_tab : 'Positions';
    final body = switch (current) {
      'Waiting orders' => _waiting(portfolio, open),
      'History' => _history(trades, orders),
      _ => _positions(context, portfolio),
    };
    return Panel(
      child: WDiv(className: 'flex flex-col items-stretch', children: [
        _tab_row([
          TextTab('Portfolio', size: panel_primary_size, selected: !show_watchlist, on_tap: () => setState(() => show_watchlist = false)),
          TextTab('Watchlist', size: panel_primary_size, selected: show_watchlist, on_tap: () => setState(() => show_watchlist = true)),
        ]),
        if (show_watchlist)
          _WatchlistTab(page: watchlist_page, on_page: (page) => setState(() => watchlist_page = page))
        else ...[
          if (names.length > 1)
            _tab_row([
              for (final name in names)
                TextTab(
                  name == 'Waiting orders' && open.isNotEmpty ? 'Waiting orders (${open.length})' : name,
                  size: panel_body_size,
                  selected: current == name,
                  on_tap: () => setState(() => sub_tab = name),
                ),
            ]),
          body,
        ],
      ]),
    );
  }

  // the tab label, not its hover area, lines up with the rows below
  Widget _tab_row(List<Widget> tabs) => Transform.translate(offset: const Offset(-10, 0), child: WDiv(className: 'wrap', children: tabs));

  Widget _history(List<dynamic> trades, List<dynamic> orders) {
    history_page = clamp_page(history_entries(trades, orders).length, history_page);
    return TradeHistory(
      trades: trades,
      orders: orders,
      page: history_page,
      on_page: (page) => setState(() => history_page = page),
      body_size: panel_body_size,
      meta_size: panel_meta_size,
    );
  }

  Widget _positions(BuildContext context, Portfolio portfolio) {
    final positions = portfolio.positions;
    if (positions.isEmpty) {
      return ReservedRows(
        height: page_size_default * position_row_height_wide,
        child: WDiv(className: 'pt-2 flex flex-col items-start gap-3', children: [
          Text('Nothing bought yet. Your ${usd(portfolio.cash, 0)} is all cash.', style: _panel_style(panel_body_size)),
          FilledButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse stocks')),
        ]),
      );
    }
    positions_page = clamp_page(positions.length, positions_page);
    return WDiv(
      className: 'pt-2',
      child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= positions_wide_width;
        final row_height = wide ? position_row_height_wide : position_row_height_narrow;
        return WDiv(className: 'flex flex-col items-stretch', children: [
          if (wide) _table_header(context),
          ReservedRows(
            height: page_size_default * row_height,
            child: WDiv(className: 'flex flex-col items-stretch', children: [
              for (final position in page_items(positions, positions_page))
                _position_row(context, position, portfolio.prices[position['ticker']]!, wide),
            ]),
          ),
          Pager(
            total: positions.length,
            page: positions_page,
            label_size: panel_meta_size,
            on_page: (page) => setState(() => positions_page = page),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-10, 0),
              child: TextButton.icon(
                icon: const SolarIcon('arrow-right', size: 18),
                label: Text(positions.length > 10 ? 'Simulate the 10 largest positions' : 'Simulate these positions'),
                onPressed: () =>
                    Navigator.pushNamed(context, '/simulator', arguments: Paper.simulator_holdings(positions, prices: portfolio.prices)),
              ),
            ),
          ),
        ]);
      }),
    );
  }

  Widget _table_line(Widget stock, List<Widget> cells) => WDiv(className: 'flex items-center gap-3', children: [
        WDiv(className: 'flex-1', child: stock),
        for (final cell in cells) WDiv(className: 'w-[112px] flex flex-col items-end', child: cell),
      ]);

  Widget _table_header(BuildContext context) {
    final heading = _panel_style(panel_meta_size, weight: FontWeight.w500, color: muted);
    return WDiv(
      className: 'pb-2',
      child: _table_line(Text('Stock', style: heading), [
        for (final name in ['Shares', 'Avg cost', 'Last', 'Value', 'Profit / loss']) Text(name, style: heading, textAlign: TextAlign.right),
      ]),
    );
  }

  Widget _position_row(BuildContext context, dynamic position, double price, bool wide) {
    final ticker = position['ticker'] as String;
    final qty = position['qty'] as num;
    final cost = (position['avg_cost'] as num).toDouble();
    final pnl = (price - cost) * qty;
    final up = pnl >= 0;
    final pnl_percent = cost == 0 ? 0.0 : (price / cost - 1).abs();
    final name = Text(
      Api.directory[ticker]?['name'] as String? ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _panel_style(panel_meta_size, color: muted),
    );
    final logo = StockLogo(ticker, size: 32);
    Widget figure(String value) => Text(value, style: _panel_style(panel_body_size, weight: FontWeight.w500));
    Widget change(String value) => Text(value, style: _panel_style(panel_meta_size, color: up ? gain_text : loss_text));
    Widget head(Widget second) => WDiv(className: 'flex items-center gap-[10px]', children: [
          logo,
          WDiv(className: 'flex-1 flex flex-col items-start', children: [
            Text(ticker, style: _panel_style(panel_body_size, weight: FontWeight.w500)),
            second,
          ]),
        ]);

    final Widget line;
    if (wide) {
      line = _table_line(head(name), [
        figure('$qty'),
        figure(usd(cost)),
        figure(usd(price)),
        figure(usd(price * qty)),
        WDiv(className: 'flex flex-col items-end', children: [
          change('${up ? '↑' : '↓'} ${signed_usd(pnl)}'),
          change(percent(pnl_percent, 2)),
        ]),
      ]);
    } else {
      final detail = Text('$qty shares at ${usd(cost)} avg', maxLines: 2, overflow: TextOverflow.ellipsis, style: _panel_style(panel_meta_size, color: muted));
      line = WDiv(className: 'flex items-center gap-2', children: [
        WDiv(className: 'flex-1', child: head(detail)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 128),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: WDiv(className: 'flex flex-col items-end', children: [
              figure(usd(price * qty)),
              change('${up ? '↑' : '↓'} ${signed_usd(pnl)}'),
              change(percent(pnl_percent, 2)),
            ]),
          ),
        ),
      ]);
    }
    return bleed(
      Tappable(
        on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
        hover: primary_soft,
        child: _fixed_row(line, wide ? position_row_height_wide : position_row_height_narrow),
      ),
      12,
    );
  }

  Widget _waiting(Portfolio portfolio, List<dynamic> open) {
    waiting_page = clamp_page(open.length, waiting_page);
    return WDiv(
      className: 'pt-2',
      child: WaitingOrders(
        orders: open,
        page: waiting_page,
        on_page: (page) => setState(() => waiting_page = page),
        price_of: (ticker) => LivePrices.quotes.value[ticker]?.price ?? portfolio.prices[ticker],
        market_open: portfolio.market_open,
        on_cancel: Paper.cancel,
        on_changed: reload,
        body_size: panel_body_size,
        meta_size: panel_meta_size,
      ),
    );
  }
}

Widget _see_all(BuildContext context, String route) => WDiv(
      className: 'flex flex-col items-start',
      child: TextButton(onPressed: () => Navigator.pushNamed(context, route), child: const Text('See all')),
    );

Widget _stock_row(Quote quote) => CompactStock(quote.ticker, value: ChangeText(quote.change), note: usd(quote.close));

/// Penguat dan pelemah teratas, dari harga live terhadap penutupan sebelumnya.
class _MarketsCard extends StatelessWidget {
  const _MarketsCard();

  @override
  Widget build(BuildContext context) {
    return Loader<List<Quote>>(
      skeleton: Skeleton.rows(6),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(builder: (context) {
        final sorted = [...quotes]..sort((a, b) => b.change.compareTo(a.change));
        return Panel(
          title: 'Markets',
          child: WDiv(className: 'flex flex-col items-stretch', children: [
            WText('Top gainers', className: 'font-sans text-meta font-medium text-muted'),
            ...sorted.take(3).map(_stock_row),
            WDiv(className: 'h-3'),
            WText('Top losers', className: 'font-sans text-meta font-medium text-muted'),
            ...sorted.reversed.take(3).map(_stock_row),
            WDiv(className: 'h-2'),
            const LiveNote(),
            _see_all(context, '/stocks'),
          ]),
        );
      }),
    );
  }
}

/// Isi tab Watchlist di Home: harga live saham berbintang, lima per halaman, dan tautan ke halaman Watchlist.
class _WatchlistTab extends StatelessWidget {
  const _WatchlistTab({required this.page, required this.on_page});

  final int page;
  final ValueChanged<int> on_page;

  @override
  Widget build(BuildContext context) {
    return Loader<List<Quote>>(
      skeleton: Skeleton.rows(4),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(
        builder: (context) => ValueListenableBuilder<List<String>>(
          valueListenable: Api.watchlist,
          builder: (context, watched, _) {
            final starred = [for (final quote in quotes) if (watched.contains(quote.ticker)) quote];
            final current = clamp_page(starred.length, page);
            return WDiv(className: 'pt-2 flex flex-col items-stretch', children: [
              ReservedRows(
                height: page_size_default * watchlist_row_height,
                child: starred.isEmpty
                    ? _empty(context)
                    : WDiv(className: 'flex flex-col items-stretch', children: [
                        for (final quote in page_items(starred, current)) _row(context, quote),
                      ]),
              ),
              if (starred.isNotEmpty) Pager(total: starred.length, page: current, label_size: panel_meta_size, on_page: on_page),
              _see_all(context, '/watchlist'),
            ]);
          },
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return WDiv(className: 'flex flex-col items-start gap-3 pb-1', children: [
      WDiv(className: 'flex flex-col items-start gap-1', children: [
        Text('Your watchlist is empty', style: _panel_style(size_heading, weight: FontWeight.w500)),
        Text('Tap the star next to any stock to follow it here.', style: _panel_style(panel_body_size, color: muted)),
      ]),
      FilledButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse all stocks')),
    ]);
  }

  Widget _row(BuildContext context, Quote quote) {
    final ticker = quote.ticker;
    final up = quote.change >= 0;
    final name = Api.directory[ticker]?['name'] as String? ?? '';
    final line = WDiv(className: 'flex items-center gap-[10px]', children: [
      StockLogo(ticker, size: 32),
      WDiv(className: 'flex-1 flex flex-col items-start', children: [
        Text(ticker, style: _panel_style(panel_body_size, weight: FontWeight.w500)),
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _panel_style(panel_meta_size, color: muted)),
      ]),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 128),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: WDiv(className: 'flex flex-col items-end', children: [
            Text(usd(quote.close), style: _panel_style(panel_body_size, weight: FontWeight.w500)),
            Text(
              '${up ? '↑' : '↓'} ${percent(quote.change.abs(), 2)}',
              style: _panel_style(panel_meta_size, color: up ? gain_text : loss_text),
            ),
          ]),
        ),
      ),
    ]);
    return bleed(
      Row(children: [
        Expanded(
          child: Tappable(
            on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
            hover: primary_soft,
            child: _fixed_row(line, watchlist_row_height),
          ),
        ),
        WatchStar(ticker, size: 20),
      ]),
      12,
    );
  }
}

/// Peta sektor yang sama dengan halaman Sectors; mengetuk sektor membuka halaman itu.
class _SectorCard extends StatelessWidget {
  const _SectorCard({required this.refresh});

  final int refresh;

  Future<Map<String, dynamic>> load() async {
    await Api.stocks();
    return await Api.get('/sectors/today') as Map<String, dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      refresh: refresh,
      load: load,
      skeleton: Skeleton.block(200),
      builder: (context, data) {
        final sectors = data['sectors'] as List;
        if (sectors.isEmpty) return const SizedBox.shrink();
        return Panel(
          title: 'Sector sentiment',
          subtitle: short_date(data['day'] as String?),
          child: WDiv(className: 'flex flex-col items-stretch', children: [
            SectorHeatmap(sectors, compact: true, on_select: (_) => Navigator.pushNamed(context, '/sectors')),
            _see_all(context, '/sectors'),
          ]),
        );
      },
    );
  }
}

class _LatestNewsCard extends StatelessWidget {
  const _LatestNewsCard({required this.refresh});

  final int refresh;

  Future<dynamic> load() async {
    await Api.stocks();
    return Api.get('/news/today');
  }

  @override
  Widget build(BuildContext context) {
    return Loader<dynamic>(
      refresh: refresh,
      load: load,
      skeleton: Skeleton.news(),
      builder: (context, data) => Panel(
        title: 'Latest news',
        child: WDiv(className: 'flex flex-col items-stretch', children: [
          NewsList((data['items'] as List).take(3).toList()),
          _see_all(context, '/news'),
        ]),
      ),
    );
  }
}

/// (nama, nilai): kas dan lima posisi terbesar; sisanya digabung.
List<(String, double)> allocation_slices(Portfolio portfolio) {
  const largest_count = 5;
  final rows = [
    for (final position in portfolio.positions)
      (position['ticker'] as String, portfolio.prices[position['ticker']]! * (position['qty'] as num))
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final slices = <(String, double)>[];
  var other = 0.0;
  for (final (index, row) in rows.indexed) {
    if (index < largest_count) {
      slices.add((row.$1, row.$2));
    } else {
      other += row.$2;
    }
  }
  if (other > 0) slices.add(('Other', other));
  slices.add(('Cash', portfolio.cash));
  return slices;
}
