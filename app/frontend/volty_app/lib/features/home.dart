import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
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

String signed_usd(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

/// Beranda: saldo dan nilai portofolio dulu, lalu posisi, order, watchlist, mover, dan berita.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StreamSubscription<dynamic>? subscription;
  String? watching;
  var refresh = 0;

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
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
    final data = await Future.wait<dynamic>([Paper.account(), Paper.orders(), Paper.trades()]);
    watch((data[0] as Map<String, dynamic>)['notify'] as String?);
    return {'account': data[0], 'orders': data[1], 'trades': data[2]};
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      const PageTitle('Home'),
      Loader<Map<String, dynamic>>(
        refresh: refresh,
        skeleton: Skeleton.block(260),
        load: load,
        builder: _dashboard,
      ),
    ]);
  }

  Widget _dashboard(BuildContext context, Map<String, dynamic> data) {
    final account = data['account'] as Map<String, dynamic>;
    final open = (data['orders'] as List).where((order) => order['status'] == 'open').toList();
    final trades = data['trades'] as List;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      LiveBuilder(builder: (context) => _hero(context, Portfolio(account))),
      Columns(
        left_flex: 3,
        right_flex: 2,
        left: [
          LiveBuilder(builder: (context) => _positions(context, Portfolio(account))),
          if (open.isNotEmpty) _waiting(context, open),
          if (trades.isNotEmpty) _history(context, trades),
        ],
        right: const [_MarketLists(), MarketPulse(), _NewsHighlights()],
      ),
    ]);
  }

  Widget _hero(BuildContext context, Portfolio portfolio) {
    final text = Theme.of(context).textTheme;
    final up = portfolio.pnl >= 0;
    final change = Text.rich(TextSpan(children: [
      TextSpan(
          text: '${up ? '↑' : '↓'} ${signed_usd(portfolio.pnl)} (${percent((portfolio.pnl / portfolio.initial).abs(), 2)})',
          style: display_style(size_body, color: up ? gain_text : loss_text)),
      TextSpan(text: '  since the start', style: text.bodySmall),
    ]));
    final note = LivePrices.note();
    final figures = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
      Text('Total portfolio value', style: text.bodySmall),
      Text(usd(portfolio.equity), style: display_style(size_hero)),
      change,
      const SizedBox(height: 8),
      Wrap(spacing: 40, runSpacing: 12, children: [
        Metric('Active balance', usd(portfolio.cash)),
        Metric('Invested', usd(portfolio.invested)),
        Metric('Market', portfolio.market_open ? 'Open' : 'Closed', note: note.isEmpty ? null : note),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 8, children: [
        FilledButton(onPressed: () => show_order_ticket(context, on_done: reload), child: const Text('Buy')),
        if (portfolio.positions.isNotEmpty)
          OutlinedButton(onPressed: () => show_order_ticket(context, side: 'sell', on_done: reload), child: const Text('Sell')),
      ]),
      const SizedBox(height: 4),
      Text(paper_disclaimer, style: text.bodySmall),
    ]);
    if (portfolio.positions.isEmpty) return figures;
    final allocation = _Allocation(allocation_slices(portfolio));
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 900) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [figures, allocation]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 40, children: [
        Expanded(flex: 3, child: figures),
        Expanded(flex: 2, child: allocation),
      ]);
    });
  }

  Widget _positions(BuildContext context, Portfolio portfolio) {
    final positions = portfolio.positions;
    if (positions.isEmpty) {
      return Panel(
        title: 'Positions',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Text(
              'You have not bought anything yet. Your ${usd(portfolio.cash, 0)} of virtual money is all cash. '
              'Buy a stock at the latest live price and follow it here.',
              style: Theme.of(context).textTheme.bodyMedium),
          FilledButton(
              onPressed: () => show_order_ticket(context, on_done: reload), child: const Text('Buy your first stock')),
        ]),
      );
    }
    return Panel(
      title: 'Positions',
      subtitle: 'Value follows the latest live price.',
      child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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

  Widget _table_line(Widget stock, List<Widget> cells, Widget action) => Row(spacing: 12, children: [
        Expanded(child: stock),
        for (final cell in cells) SizedBox(width: 92, child: Align(alignment: Alignment.centerRight, child: cell)),
        SizedBox(width: 56, child: action),
      ]);

  Widget _table_header(BuildContext context) {
    final label = Theme.of(context).textTheme.labelSmall!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _table_line(Text('Stock', style: label), [
        for (final name in ['Shares', 'Avg cost', 'Last', 'Value', 'Profit / loss']) Text(name, style: label, textAlign: TextAlign.right),
      ], const SizedBox.shrink()),
    );
  }

  Widget _position_row(BuildContext context, dynamic position, double price, bool wide) {
    final text = Theme.of(context).textTheme;
    final figure = display_style(size_body);
    final ticker = position['ticker'] as String;
    final qty = position['qty'] as num;
    final cost = (position['avg_cost'] as num).toDouble();
    final pnl = (price - cost) * qty;
    final up = pnl >= 0;
    final tone = up ? gain_text : loss_text;
    final pnl_percent = cost == 0 ? 0.0 : (price / cost - 1).abs();
    final sell = TextButton(
        onPressed: () => show_order_ticket(context, ticker: ticker, side: 'sell', on_done: reload), child: const Text('Sell'));
    final name = Text(Api.directory[ticker]?['name'] as String? ?? '', style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis);
    final logo = StockLogo(ticker, size: 30);
    Widget head(Widget second) => Row(spacing: 10, children: [
          logo,
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ticker, style: text.titleMedium), second])),
        ]);

    final Widget line;
    if (wide) {
      line = _table_line(head(name), [
        Text('$qty', style: figure),
        Text(usd(cost), style: figure),
        Text(usd(price), style: figure),
        Text(usd(price * qty), style: figure),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${up ? '↑' : '↓'} ${signed_usd(pnl)}', style: text.bodySmall!.copyWith(color: tone)),
          Text(percent(pnl_percent, 2), style: text.bodySmall!.copyWith(color: tone)),
        ]),
      ], sell);
    } else {
      line = Row(spacing: 8, children: [
        Expanded(child: head(Text('$qty shares · avg ${usd(cost)}', style: text.bodySmall, maxLines: 2))),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(usd(price * qty), style: figure),
              Text('${up ? '↑' : '↓'} ${signed_usd(pnl)}', style: text.bodySmall!.copyWith(color: tone)),
              Text(percent(pnl_percent, 2), style: text.bodySmall!.copyWith(color: tone)),
            ]),
          ),
        ),
        sell,
      ]);
    }
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4), child: line),
    );
  }

  Widget _waiting(BuildContext context, List<dynamic> open) {
    final text = Theme.of(context).textTheme;
    return Panel(
      title: 'Waiting orders',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final order in open)
          Row(spacing: 8, children: [
            Expanded(child: Text(order_summary(order), style: text.bodyMedium)),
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
    final text = Theme.of(context).textTheme;
    Widget row(dynamic trade) {
      final realized = trade['realized_pnl'] as num?;
      final when = DateTime.parse(trade['executed_at'] as String);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Text(
                '${trade['side'] == 'buy' ? 'Bought' : 'Sold'} ${trade['qty']} ${trade['ticker']} at ${usd(trade['price'] as num)}',
                style: text.bodyMedium),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (realized != null)
              Text(signed_usd(realized), style: text.bodySmall!.copyWith(color: realized >= 0 ? gain_text : loss_text)),
            Text('${short_date(ny_day(when))}, ${ny_clock(when)} NY', style: text.bodySmall),
          ]),
        ]),
      );
    }

    return Panel(title: 'Recent trades', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final trade in trades.take(8)) row(trade)]));
  }
}

/// Watchlist dan mover memakai satu pemuatan harga, mengikuti harga live.
class _MarketLists extends StatefulWidget {
  const _MarketLists();

  @override
  State<_MarketLists> createState() => _MarketListsState();
}

class _MarketListsState extends State<_MarketLists> {
  var losers = false;

  Widget _row(Quote quote) => CompactStock(quote.ticker, value: ChangeText(quote.change), note: usd(quote.close));

  @override
  Widget build(BuildContext context) {
    return Loader<List<Quote>>(
      skeleton: Skeleton.rows(6),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(builder: (context) {
        final sorted = [...quotes]..sort((a, b) => b.change.compareTo(a.change));
        final movers = (losers ? sorted.reversed : sorted).take(5);
        return ValueListenableBuilder<List<String>>(
          valueListenable: Api.watchlist,
          builder: (context, watched, _) {
            final starred = [for (final quote in quotes) if (watched.contains(quote.ticker)) quote].take(6);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              Panel(
                title: 'Watchlist',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (starred.isEmpty) const Text('Star a stock to keep it here.') else ...starred.map(_row),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: () => Navigator.pushNamed(context, '/watchlist'), child: const Text('See all')),
                  ),
                ]),
              ),
              Panel(
                title: 'Top movers',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(children: [
                    TextTab('Gainers', selected: !losers, on_tap: () => setState(() => losers = false)),
                    TextTab('Losers', selected: losers, on_tap: () => setState(() => losers = true)),
                  ]),
                  ...movers.map(_row),
                  const SizedBox(height: 8),
                  const LiveNote(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: () => Navigator.pushNamed(context, '/movers'), child: const Text('See all')),
                  ),
                ]),
              ),
            ]);
          },
        );
      }),
    );
  }
}

class _NewsHighlights extends StatelessWidget {
  const _NewsHighlights();

  Future<dynamic> load() async {
    await Api.stocks();
    return Api.get('/news/today');
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'News highlights',
      child: Loader<dynamic>(
        skeleton: Skeleton.news(),
        load: load,
        builder: (context, data) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          NewsList((data['items'] as List).take(3).toList()),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: () => Navigator.pushNamed(context, '/news'), child: const Text('All news')),
          ),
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
    final text = Theme.of(context).textTheme;
    final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      Semantics(header: true, child: Text('Allocation', style: text.titleLarge)),
      Row(spacing: 20, children: [
        ExcludeSemantics(child: CustomPaint(size: const Size.square(120), painter: _DonutPainter(slices))),
        Expanded(
          child: Column(spacing: 6, children: [
            for (final (name, value, color) in slices)
              Row(spacing: 8, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                Expanded(child: Text(name, style: text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(percent(total == 0 ? 0 : value / total, 1), style: display_style(size_meta)),
              ]),
          ]),
        ),
      ]),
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
