import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/auth.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/order_ticket.dart';
import '../widgets/pulse.dart';
import '../widgets/skeleton.dart';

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
const column_gap = 24.0;
// the hero lives in the left column, so figures and donut sit side by side from this width
const hero_side_by_side = 520.0;

TextStyle _figure_style(double size) => TextStyle(fontFeatures: tabular, letterSpacing: tracking(size));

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
  var portfolio_tab = 0;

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
        WDiv(className: 'flex-1', child: WText('Total portfolio', className: 'font-sans text-meta text-muted')),
        if (actions != null) actions.search,
      ]);

  Widget _dashboard(BuildContext context, Map<String, dynamic> data, {required Widget label}) {
    final account = data['account'] as Map<String, dynamic>?;
    if (account == null) return _signed_out(context, label);
    final open = (data['orders'] as List).where((order) => order['status'] == 'open').toList();
    final trades = data['trades'] as List;
    final hero = LiveBuilder(builder: (context) => _hero(context, Portfolio(account), label));
    final portfolio = LiveBuilder(builder: (context) => _portfolio(context, Portfolio(account), open, trades));
    final sector = _SectorCard(refresh: market_refresh);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < wide_width) {
        return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
          hero,
          portfolio,
          const _MarketsCard(),
          const _WatchlistCard(),
          sector,
          MarketTrend(refresh: market_refresh),
          SentimentTrend(refresh: market_refresh),
          _LatestNewsCard(refresh: market_refresh),
        ]);
      }
      // Dua kolom yang berdiri sendiri: hero ada di kolom kiri, jadi tinggi kartu di kanan tidak menahan jarak
      // di atas Portfolio.
      return WDiv(className: 'flex items-start gap-6', children: [
        WDiv(className: 'flex-3 flex flex-col items-stretch gap-4', children: [
          hero,
          WDiv(className: 'h-2'),
          portfolio,
          const _MarketsCard(),
          const _WatchlistCard(),
        ]),
        WDiv(className: 'flex-2 flex flex-col items-stretch gap-4', children: [
          sector,
          MarketTrend(refresh: market_refresh),
          SentimentTrend(refresh: market_refresh),
          _LatestNewsCard(refresh: market_refresh),
        ]),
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
      const _WatchlistCard(),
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
      return WDiv(className: 'flex items-start gap-6', children: [
        WDiv(className: 'flex-3', child: markets),
        WDiv(className: 'flex-2', child: side),
      ]);
    });
  }

  Widget _hero(BuildContext context, Portfolio portfolio, Widget label) {
    final text = Theme.of(context).textTheme;
    final up = portfolio.pnl >= 0;
    final change = Text.rich(TextSpan(children: [
      TextSpan(
          text: '${up ? '↑' : '↓'} ${signed_usd(portfolio.pnl)} (${percent((portfolio.pnl / portfolio.initial).abs(), 2)})',
          style: display_style(size_body, color: up ? gain_text : loss_text)),
      TextSpan(text: '  since the start', style: text.bodySmall),
    ]));
    final note = LivePrices.note();
    final status = [
      'Invested ${usd(portfolio.invested)}',
      portfolio.market_open ? 'Market open' : 'Market closed',
      if (note.isNotEmpty) note,
    ].join(' · ');
    final figures = WDiv(className: 'flex flex-col items-start gap-1', children: [
      label,
      WText(usd(portfolio.equity), className: 'font-sans text-hero font-normal text-ink', textStyle: _figure_style(size_hero)),
      change,
      WText('Active balance ${usd(portfolio.cash)}', className: 'font-sans text-meta text-muted'),
      WDiv(className: 'h-2'),
      if (portfolio.positions.isNotEmpty) ...[
        OutlinedButton(onPressed: () => show_order_ticket(context, side: 'sell', on_done: reload), child: const Text('Sell')),
        WDiv(className: 'h-2'),
      ],
      WText(status, className: 'font-sans text-meta text-muted'),
    ]);
    if (portfolio.positions.isEmpty) return figures;
    final allocation = _Allocation(allocation_slices(portfolio));
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < hero_side_by_side) {
        return WDiv(className: 'flex flex-col items-stretch gap-6', children: [figures, allocation]);
      }
      return WDiv(className: 'flex items-start gap-10', children: [
        WDiv(className: 'flex-3', child: figures),
        WDiv(className: 'flex-2', child: allocation),
      ]);
    });
  }

  /// Posisi, dan di bawahnya (sebagai tab) order menunggu dan transaksi terakhir bila ada.
  Widget _portfolio(BuildContext context, Portfolio portfolio, List<dynamic> open, List<dynamic> trades) {
    final tabs = ['Positions', if (open.isNotEmpty) 'Waiting orders (${open.length})', if (trades.isNotEmpty) 'Recent trades'];
    final current = portfolio_tab < tabs.length ? portfolio_tab : 0;
    final body = switch (tabs[current].split(' (').first) {
      'Waiting orders' => _waiting(context, open),
      'Recent trades' => _history(context, trades),
      _ => _positions(context, portfolio),
    };
    return Panel(
      title: 'Portfolio',
      child: WDiv(className: 'flex flex-col items-stretch', children: [
        if (tabs.length > 1)
          WDiv(className: 'wrap', children: [
            for (final (index, name) in tabs.indexed)
              TextTab(name, selected: current == index, on_tap: () => setState(() => portfolio_tab = index)),
          ]),
        body,
      ]),
    );
  }

  Widget _positions(BuildContext context, Portfolio portfolio) {
    final positions = portfolio.positions;
    if (positions.isEmpty) {
      return WDiv(className: 'pt-2 flex flex-col items-start gap-3', children: [
        WText(
            'You have not bought anything yet. Your ${usd(portfolio.cash, 0)} of virtual money is all cash. '
            'Buy a stock at the latest live price and follow it here.',
            className: 'font-sans text-body text-ink'),
        FilledButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('Browse stocks')),
      ]);
    }
    return WDiv(
      className: 'pt-2',
      child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return WDiv(className: 'flex flex-col items-stretch', children: [
          if (wide) _table_header(context),
          for (final position in positions) _position_row(context, position, portfolio.prices[position['ticker']]!, wide),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text(positions.length > 10 ? 'Simulate the 10 largest positions' : 'Simulate these positions'),
              onPressed: () =>
                  Navigator.pushNamed(context, '/simulator', arguments: Paper.simulator_holdings(positions, prices: portfolio.prices)),
            ),
          ),
        ]);
      }),
    );
  }

  Widget _table_line(Widget stock, List<Widget> cells, Widget action) => WDiv(className: 'flex items-center gap-3', children: [
        WDiv(className: 'flex-1', child: stock),
        for (final cell in cells) WDiv(className: 'w-[92px] flex flex-col items-end', child: cell),
        WDiv(className: 'w-14', child: action),
      ]);

  Widget _table_header(BuildContext context) {
    return WDiv(
      className: 'pb-2',
      child: _table_line(WText('Stock', className: 'font-sans text-meta font-medium text-muted'), [
        for (final name in ['Shares', 'Avg cost', 'Last', 'Value', 'Profit / loss'])
          WText(name, className: 'font-sans text-meta font-medium text-muted text-right'),
      ], const SizedBox.shrink()),
    );
  }

  Widget _position_row(BuildContext context, dynamic position, double price, bool wide) {
    final ticker = position['ticker'] as String;
    final qty = position['qty'] as num;
    final cost = (position['avg_cost'] as num).toDouble();
    final pnl = (price - cost) * qty;
    final up = pnl >= 0;
    final pnl_percent = cost == 0 ? 0.0 : (price / cost - 1).abs();
    final sell = TextButton(
        onPressed: () => show_order_ticket(context, ticker: ticker, side: 'sell', on_done: reload), child: const Text('Sell'));
    final name = WText(Api.directory[ticker]?['name'] as String? ?? '', className: 'font-sans text-meta text-muted truncate');
    final logo = StockLogo(ticker, size: 30);
    Widget figure(String value) => WText(value, className: 'font-sans text-body font-medium text-ink', textStyle: _figure_style(size_body));
    Widget change(String value) => WText(value, className: up ? 'font-sans text-meta text-gain-text' : 'font-sans text-meta text-loss-text');
    Widget head(Widget second) => WDiv(className: 'flex items-center gap-[10px]', children: [
          logo,
          WDiv(className: 'flex-1 flex flex-col items-start', children: [
            WText(ticker, className: 'font-sans text-body font-medium text-ink'),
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
      ], sell);
    } else {
      line = WDiv(className: 'flex items-center gap-2', children: [
        WDiv(className: 'flex-1', child: head(WText('$qty shares · avg ${usd(cost)}', className: 'font-sans text-meta text-muted line-clamp-2'))),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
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
        sell,
      ]);
    }
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: WDiv(className: 'py-[6px] px-1', child: line),
    );
  }

  Widget _waiting(BuildContext context, List<dynamic> open) {
    return WDiv(
      className: 'pt-2',
      child: WDiv(className: 'flex flex-col items-stretch', children: [
        for (final order in open)
          WDiv(className: 'flex items-center gap-2', children: [
            WDiv(className: 'flex-1', child: WText(order_summary(order), className: 'font-sans text-body text-ink')),
            TextButton(
                onPressed: () async {
                  try {
                    await Paper.cancel(order['id'] as String);
                  } catch (_) {}
                  reload();
                },
                child: const Text('Cancel')),
          ]),
      ]),
    );
  }

  Widget _history(BuildContext context, List<dynamic> trades) {
    Widget row(dynamic trade) {
      final realized = trade['realized_pnl'] as num?;
      final when = DateTime.parse(trade['executed_at'] as String);
      return WDiv(
        className: 'py-1',
        child: WDiv(className: 'flex items-center gap-2', children: [
          WDiv(
            className: 'flex-1',
            child: WText(
                '${trade['side'] == 'buy' ? 'Bought' : 'Sold'} ${trade['qty']} ${trade['ticker']} at ${usd(trade['price'] as num)}',
                className: 'font-sans text-body text-ink'),
          ),
          WDiv(className: 'flex flex-col items-end', children: [
            if (realized != null)
              WText(signed_usd(realized),
                  className: realized >= 0 ? 'font-sans text-meta text-gain-text' : 'font-sans text-meta text-loss-text'),
            WText('${short_date(ny_day(when))}, ${ny_clock(when)} NY', className: 'font-sans text-meta text-muted'),
          ]),
        ]),
      );
    }

    return WDiv(
        className: 'pt-2',
        child: WDiv(className: 'flex flex-col items-stretch', children: [for (final trade in trades.take(8)) row(trade)]));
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

class _WatchlistCard extends StatelessWidget {
  const _WatchlistCard();

  @override
  Widget build(BuildContext context) {
    return Loader<List<Quote>>(
      skeleton: Skeleton.rows(4),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(
        builder: (context) => ValueListenableBuilder<List<String>>(
          valueListenable: Api.watchlist,
          builder: (context, watched, _) {
            final starred = [for (final quote in quotes) if (watched.contains(quote.ticker)) quote].take(6);
            return Panel(
              title: 'Watchlist',
              child: WDiv(className: 'flex flex-col items-stretch', children: [
                if (starred.isEmpty) WText('Star a stock to keep it here.', className: 'font-sans text-body text-ink') else ...starred.map(_stock_row),
                _see_all(context, '/watchlist'),
              ]),
            );
          },
        ),
      ),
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

/// (nama, nilai, warna): kas dan lima posisi terbesar; sisanya digabung. Tanpa hijau/merah, itu untuk naik/turun.
List<(String, double, Color)> allocation_slices(Portfolio portfolio) {
  final palette = [primary_strong, ink, compare_colors[2], compare_colors[3], primary];
  final rows = [
    for (final position in portfolio.positions)
      (position['ticker'] as String, portfolio.prices[position['ticker']]! * (position['qty'] as num))
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final slices = <(String, double, Color)>[];
  var other = 0.0;
  for (final (index, row) in rows.indexed) {
    if (index < palette.length) {
      slices.add((row.$1, row.$2, palette[index]));
    } else {
      other += row.$2;
    }
  }
  if (other > 0) slices.add(('Other', other, border));
  slices.add(('Cash', portfolio.cash, muted));
  return slices;
}

/// Donat alokasi portofolio dengan legenda; persen di legenda membawa angkanya, warna bukan satu-satunya penanda.
class _Allocation extends StatelessWidget {
  const _Allocation(this.slices);

  final List<(String, double, Color)> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
    return WDiv(className: 'flex flex-col items-start gap-3', children: [
      Semantics(header: true, child: WText('Allocation', className: 'font-sans text-heading font-medium text-ink')),
      LayoutBuilder(builder: (context, constraints) {
        final donut = ExcludeSemantics(child: CustomPaint(size: const Size.square(120), painter: _DonutPainter(slices)));
        final legend = WDiv(className: 'flex flex-col gap-[6px]', children: [
          for (final (name, value, color) in slices)
            WDiv(className: 'flex items-center gap-2', children: [
              WDiv(className: 'size-[10px] rounded-full', backgroundColor: color),
              WDiv(className: 'flex-1', child: WText(name, className: 'font-sans text-body text-ink truncate')),
              WText(percent(total == 0 ? 0 : value / total, 1),
                  className: 'font-sans text-meta font-medium text-ink', textStyle: _figure_style(size_meta)),
            ]),
        ]);
        // in a narrow slot the legend does not fit beside the donut, so it goes below it
        if (constraints.maxWidth < 280) {
          return WDiv(className: 'flex flex-col items-stretch gap-3', children: [
            WDiv(className: 'flex flex-col items-start', child: donut),
            legend,
          ]);
        }
        return WDiv(className: 'flex items-center gap-5', children: [donut, WDiv(className: 'flex-1', child: legend)]);
      }),
    ]);
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices);

  final List<(String, double, Color)> slices;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    final arc_area = rect.deflate(stroke / 2);
    var start = -pi / 2;
    for (final (_, value, color) in slices) {
      final sweep = 2 * pi * value / total;
      // celah kecil antar irisan; irisan tunggal tetap satu cincin penuh
      final gap = slices.length > 1 ? min(0.04, sweep / 2) : 0.0;
      canvas.drawArc(
          arc_area,
          start + gap / 2,
          max(sweep - gap, 0.001),
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices != slices;
}
