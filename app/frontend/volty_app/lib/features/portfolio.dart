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
import '../widgets/glass.dart';
import '../widgets/history.dart';
import '../widgets/logo.dart';
import '../widgets/pager.dart';
import '../widgets/skeleton.dart';
import '../widgets/stock_extras.dart' show EquityChart;
import '../widgets/stroke_icon.dart';
import 'home.dart' show Portfolio, allocation_slices, column_gap, hero_total_size, wide_width;

String signed(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

Color tone(num value) => value >= 0 ? gain_text : loss_text;

String signed_percent(num fraction, [int digits = 1]) => '${fraction >= 0 ? '+' : '−'}${percent(fraction.abs(), digits)}';

String arrow(num value) => value >= 0 ? '↑' : '↓';

const row_height = 48.0;
const table_wide_width = 720.0;
const range_names = ['1W', '1M', '3M', 'All'];
const _range_days = {'1W': 6, '1M': 30, '3M': 90};

TextStyle _style(double size, {FontWeight? weight, Color color = ink}) =>
    display_style(size, weight: weight, color: color).copyWith(fontFeatures: tabular);

String _iso_day(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

class _Row {
  _Row(this.position, this.price, this.equity) {
    ticker = position['ticker'] as String;
    qty = position['qty'] as num;
    avg_cost = (position['avg_cost'] as num).toDouble();
    value = price * qty;
    weight = equity == 0 ? 0 : value / equity;
    unrealized = (price - avg_cost) * qty;
    change = avg_cost * qty == 0 ? 0 : unrealized / (avg_cost * qty);
  }

  final Map<String, dynamic> position;
  final double price;
  final double equity;
  late final String ticker;
  late final num qty;
  late final double avg_cost;
  late final double value;
  late final double weight;
  late final double unrealized;
  late final double change;

  String get name => Api.directory[ticker]?['name'] as String? ?? '';

  num sort_value(String key) => switch (key) {
        'qty' => qty,
        'avg' => avg_cost,
        'last' => price,
        'value' => value,
        'weight' => weight,
        'unrealized' => unrealized,
        'return' => change,
        _ => 0,
      };
}

/// Laporan kinerja akun latihan: nilai, grafik, alokasi, statistik, lalu posisi, riwayat, dan laba per saham.
class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  StreamSubscription<dynamic>? subscription;
  String? watching;
  var refresh = 0;

  var range = 'All';
  String? custom_from;
  String? custom_to;
  var tab = 'Positions';
  var position_filter = 'All';
  var side_filter = 'All';
  var sort_key = 'weight';
  var sort_down = true;
  var positions_page = 0;
  var history_page = 0;
  final query = TextEditingController();

  @override
  void initState() {
    super.initState();
    Auth.instance.user.addListener(reload);
  }

  @override
  void dispose() {
    Auth.instance.user.removeListener(reload);
    subscription?.cancel();
    query.dispose();
    super.dispose();
  }

  void reload() {
    if (mounted) setState(() => refresh++);
  }

  void watch(String? token) {
    if (token == null || token == watching) return;
    watching = token;
    subscription?.cancel();
    subscription = Api.events(['account:$token']).listen((_) => reload());
  }

  Future<Map<String, dynamic>> load() async {
    await Api.stocks();
    try {
      final data = await Future.wait<dynamic>([Paper.account(), Paper.performance(), Paper.equity(), Paper.trades(), Paper.orders()]);
      watch((data[0] as Map<String, dynamic>)['notify'] as String?);
      return {
        'account': data[0],
        'performance': data[1],
        'points': (data[2] as Map<String, dynamic>)['points'] as List,
        'trades': data[3],
        'orders': data[4],
      };
    } on ApiError catch (error) {
      if (error.status != 401) rethrow;
      return {'account': null};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      refresh: refresh,
      skeleton: Skeleton.block(320),
      load: load,
      builder: (context, data) {
        final account = data['account'] as Map<String, dynamic>?;
        if (account == null) {
          return WDiv(className: 'flex flex-col items-stretch gap-4', children: [const PageTitle('Portfolio'), _signed_out(context)]);
        }
        return _report(context, data);
      },
    );
  }

  Widget _signed_out(BuildContext context) => WDiv(className: 'flex flex-col items-start gap-2', children: [
        const WText('Sign in to see how your practice portfolio is doing.', className: 'text-body text-ink'),
        TextButton(onPressed: () => Navigator.pushNamed(context, '/sign-in'), child: const Text('Sign in')),
      ]);

  (String, String)? _range(List<dynamic> points) {
    if (points.isEmpty) return null;
    final first = points.first['day'] as String, last = points.last['day'] as String;
    if (range == 'Custom') return (custom_from ?? first, custom_to ?? last);
    final span = _range_days[range];
    if (span == null) return (first, last);
    final start = _iso_day(DateTime.parse(last).subtract(Duration(days: span)));
    final day = points.map((point) => point['day'] as String).firstWhere((day) => day.compareTo(start) >= 0, orElse: () => first);
    return (day, last);
  }

  Future<void> pick_range(BuildContext context, List<dynamic> points) async {
    final days = {for (final point in points) point['day'] as String};
    final current = _range(points)!;
    final first = DateTime.parse(points.first['day'] as String), last = DateTime.parse(points.last['day'] as String);
    bool trading_day(DateTime day) => days.contains(_iso_day(day));
    final start = await show_glass_date_picker(
      context,
      initial_date: DateTime.parse(current.$1),
      first_date: first,
      last_date: last,
      selectable_day_predicate: trading_day,
      help_text: 'From',
    );
    if (start == null || !context.mounted) return;
    var end_initial = DateTime.parse(current.$2);
    if (end_initial.isBefore(start)) end_initial = start;
    final end = await show_glass_date_picker(
      context,
      initial_date: end_initial,
      first_date: start,
      last_date: last,
      selectable_day_predicate: trading_day,
      help_text: 'To',
    );
    if (end == null) return;
    setState(() {
      range = 'Custom';
      custom_from = _iso_day(start);
      custom_to = _iso_day(end);
      history_page = 0;
    });
  }

  Widget _report(BuildContext context, Map<String, dynamic> data) {
    final portfolio = Portfolio(data['account'] as Map<String, dynamic>);
    final performance = data['performance'] as Map<String, dynamic>;
    final points = data['points'] as List<dynamic>;
    final window = _range(points);
    final left = _left(context, portfolio, performance, points, window);
    final right = _right(context, portfolio, performance);
    return WDiv(className: 'flex flex-col items-stretch', children: [
      _top(context, points, window),
      WDiv(className: 'h-4'),
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < wide_width) {
          return WDiv(className: 'flex flex-col items-stretch gap-6', children: [left, right]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: left),
          const SizedBox(width: column_gap),
          Expanded(flex: 2, child: right),
        ]);
      }),
      WDiv(className: 'h-6'),
      _tabs(context, portfolio, data, window),
    ]);
  }

  Widget _top(BuildContext context, List<dynamic> points, (String, String)? window) {
    final controls = [
      for (final name in range_names)
        TextTab(name, size: 14, min_height: 44, selected: range == name, on_tap: () => setState(() {
              range = name;
              history_page = 0;
            })),
      if (window != null)
        Tappable(
          on_tap: () => pick_range(context, points),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                const StrokeIcon('calendar', color: muted),
                Text('${short_date(window.$1)} to ${short_date(window.$2)}', style: _style(14)),
              ]),
            ),
          ),
        ),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 620) {
        return WDiv(className: 'flex flex-col items-start gap-1', children: [
          const PageTitle('Portfolio'),
          Transform.translate(offset: const Offset(-10, 0), child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: controls)),
        ]);
      }
      return Row(children: [
        const Expanded(child: PageTitle('Portfolio')),
        // the 44 px tap targets stick out above and below, so the row is as tall as the title and the title lines up with other pages
        Align(
          widthFactor: 1,
          heightFactor: 34 / 44,
          child: Transform.translate(offset: const Offset(10, 0), child: Row(mainAxisSize: MainAxisSize.min, children: controls)),
        ),
      ]);
    });
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(header: true, child: Text(text, style: display_style(size_heading, weight: FontWeight.w500))),
      );

  Widget _left(BuildContext context, Portfolio portfolio, Map<String, dynamic> performance, List<dynamic> points, (String, String)? window) {
    final pnl = portfolio.pnl;
    final unrealized = portfolio.positions.fold<double>(
        0, (sum, row) => sum + (portfolio.prices[row['ticker']]! - (row['avg_cost'] as num)) * (row['qty'] as num));
    final realized = (portfolio.account['realized_pnl'] as num).toDouble();
    final figures = [
      _figure('wallet', 'Cash', usd(portfolio.cash)),
      _figure('pie', 'Invested', usd(portfolio.invested)),
      _figure('trend', 'Unrealized', '${arrow(unrealized)} ${signed(unrealized)}', color: tone(unrealized)),
      _figure('coins', 'Realized', '${arrow(realized)} ${signed(realized)}', color: tone(realized)),
    ];
    return WDiv(className: 'flex flex-col items-stretch', children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 14, children: [
        Text(usd(portfolio.equity), style: display_style(hero_total_size, weight: FontWeight.w400, height: 1.15).copyWith(fontFeatures: tabular)),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            '${arrow(pnl)} ${signed(pnl)} (${percent((portfolio.initial == 0 ? 0 : pnl / portfolio.initial).abs(), 2)})',
            style: _style(size_heading, weight: FontWeight.w500, color: tone(pnl)),
          ),
        ),
      ]),
      WDiv(className: 'h-3.5'),
      LayoutBuilder(builder: (context, constraints) {
        return SizedBox(width: constraints.maxWidth, child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 24, runSpacing: 14, children: figures));
      }),
      WDiv(className: 'h-4'),
      EquityChart(points, from: window?.$1, to: window?.$2, height: 190),
      WDiv(className: 'h-5'),
      _heading('Performance'),
      _stats(performance),
    ]);
  }

  Widget _figure(String icon, String label, String value, {Color color = ink}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          StrokeIcon(icon, color: primary_strong),
          Text(label, style: display_style(size_meta, weight: FontWeight.w500, color: muted)),
        ]),
        const SizedBox(height: 2),
        Text(value, style: _style(size_heading, color: color)),
      ]);

  Widget _stat(String label, String value, {String? note}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: display_style(size_meta, weight: FontWeight.w500, color: muted)),
        const SizedBox(height: 2),
        Text(value, style: _style(size_title)),
        if (note != null) Text(note, style: _style(size_meta, color: muted)),
      ]);

  Widget _stats(Map<String, dynamic> performance) {
    final trades = performance['trades'] as Map<String, dynamic>;
    if ((trades['closed'] as int) == 0) {
      return const WText('Sell some shares and your win rate, average win and loss, and best and worst trades appear here.',
          className: 'text-body text-muted');
    }
    final win_rate = trades['win_rate'] as num?;
    final avg_win = trades['avg_win'] as num?, avg_loss = trades['avg_loss'] as num?, factor = trades['profit_factor'] as num?;
    return Wrap(spacing: 32, runSpacing: 16, children: [
      _stat('Win rate', win_rate == null ? '–' : percent(win_rate, 0), note: '${trades['wins']} of ${trades['closed']} sells'),
      _stat('Average win', avg_win == null ? '–' : signed(avg_win)),
      _stat('Average loss', avg_loss == null ? '–' : signed(avg_loss)),
      _stat('Profit factor', factor == null ? '–' : number(factor)),
      _stat('Trades', '${performance['trade_count']}'),
    ]);
  }

  Widget _right(BuildContext context, Portfolio portfolio, Map<String, dynamic> performance) {
    final trades = performance['trades'] as Map<String, dynamic>;
    final days = performance['days'] as Map<String, dynamic>;
    final drawdown = days['drawdown'] as Map<String, dynamic>;
    final best = trades['best'] as Map<String, dynamic>?, worst = trades['worst'] as Map<String, dynamic>?;
    final best_day = days['best'] as Map<String, dynamic>?, worst_day = days['worst'] as Map<String, dynamic>?;
    String trade_note(Map<String, dynamic> trade) => '${trade['ticker']}, ${short_date(trade['day'] as String)}';
    final depth = (drawdown['depth'] as num).toDouble();
    final lines = [
      if (best != null) _line('trophy', 'Best trade', trade_note(best), signed(best['pnl'] as num)),
      if (worst != null) _line('flag', 'Worst trade', trade_note(worst), signed(worst['pnl'] as num)),
      if (best_day != null) _line('calendar', 'Best day', short_date(best_day['day'] as String), signed_percent(best_day['change'] as num, 2)),
      if (worst_day != null) _line('calendar', 'Worst day', short_date(worst_day['day'] as String), signed_percent(worst_day['change'] as num, 2)),
      if (depth != 0 && drawdown['peak_day'] != null)
        _line('shield', 'Biggest drop', '${short_date(drawdown['peak_day'] as String)} to ${short_date(drawdown['trough_day'] as String)}',
            signed_percent(-depth, 1)),
    ];
    return WDiv(className: 'flex flex-col items-stretch', children: [
      if (portfolio.positions.isNotEmpty) ...[
        Allocation(allocation_slices(portfolio), max_donut: 170),
        WDiv(className: 'h-5'),
      ],
      if (lines.isNotEmpty) ...[_heading('Best and worst'), ...lines],
    ]);
  }

  Widget _line(String icon, String label, String detail, String value) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(spacing: 10, children: [
          StrokeIcon(icon, color: primary_strong),
          Expanded(
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Text(label, style: _style(14, color: muted)),
              Text(detail, style: _style(size_meta, color: muted)),
            ]),
          ),
          Text(value, style: _style(size_body)),
        ]),
      );

  Widget _tab_row(List<Widget> tabs) => Transform.translate(offset: const Offset(-10, 0), child: WDiv(className: 'wrap', children: tabs));

  Widget _tabs(BuildContext context, Portfolio portfolio, Map<String, dynamic> data, (String, String)? window) {
    final performance = data['performance'] as Map<String, dynamic>;
    final body = switch (tab) {
      'History' => _history(data, window),
      'Profit by stock' => _by_ticker(context, [for (final row in performance['by_ticker'] as List) row as Map<String, dynamic>]),
      _ => _positions(context, portfolio),
    };
    return WDiv(className: 'flex flex-col items-stretch', children: [
      _tab_row([
        for (final name in ['Positions', 'History', 'Profit by stock'])
          TextTab(name, size: size_heading, min_height: 44, selected: tab == name, on_tap: () => setState(() => tab = name)),
      ]),
      if (tab != 'Profit by stock') _filters(),
      body,
    ]);
  }

  Widget _filter_tabs(List<String> names, String current, ValueChanged<String> on_pick) => Transform.translate(
        offset: const Offset(-10, 0),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final name in names) TextTab(name, size: 14, min_height: 44, selected: current == name, on_tap: () => on_pick(name)),
        ]),
      );

  Widget _filters() {
    if (tab == 'History') {
      return _filter_tabs(['All', 'Buys', 'Sells'], side_filter, (name) => setState(() {
            side_filter = name;
            history_page = 0;
          }));
    }
    final field = SizedBox(
      width: 220,
      child: TextField(
        controller: query,
        onChanged: (_) => setState(() => positions_page = 0),
        decoration: const InputDecoration(
          hintText: 'Filter stocks',
          prefixIcon: Padding(padding: EdgeInsets.all(13), child: StrokeIcon('search', size: 18, color: muted)),
        ),
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      final tabs = _filter_tabs(['All', 'Gainers', 'Losers'], position_filter, (name) => setState(() {
            position_filter = name;
            positions_page = 0;
          }));
      if (constraints.maxWidth < 520) {
        return WDiv(className: 'flex flex-col items-start gap-1', children: [tabs, SizedBox(width: constraints.maxWidth, child: field)]);
      }
      return Row(children: [tabs, const Spacer(), field]);
    });
  }

  void sort_by(String key) => setState(() {
        sort_down = sort_key == key ? !sort_down : true;
        sort_key = key;
      });

  /// Satu tabel untuk semua daftar: kolom pertama kiri, sisanya kanan; di HP hanya kolom pertama dan beberapa kolom terakhir.
  Widget _table(
    BuildContext context,
    List<(String, String)> headers,
    List<(String, List<Widget>)> rows, {
    required int narrow_keep,
    bool sortable = false,
  }) {
    final heading = display_style(size_meta + 1, weight: FontWeight.w500, color: muted);
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= table_wide_width;
      List<T> pick<T>(List<T> cells) => wide ? cells : [cells.first, ...cells.sublist(cells.length - narrow_keep)];
      Widget line(List<Widget> cells) => Row(children: [
            for (final (index, cell) in cells.indexed)
              Expanded(
                flex: index == 0 ? 3 : 2,
                child: Align(alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight, child: cell),
              ),
          ]);
      Widget head((String, String) header) {
        final (key, label) = header;
        final marker = sortable && sort_key == key ? (sort_down ? ' ↓' : ' ↑') : '';
        final text = Text('$label$marker', style: heading);
        if (!sortable) return text;
        return Semantics(
          label: 'Sort by $label',
          button: true,
          excludeSemantics: true,
          child: Tappable(on_tap: () => sort_by(key), hover: primary_soft, corner: 6, child: text),
        );
      }

      return WDiv(className: 'flex flex-col items-stretch', children: [
        SizedBox(height: 32, child: Align(alignment: Alignment.centerLeft, child: line([for (final header in pick(headers)) head(header)]))),
        for (final (ticker, cells) in rows)
          bleed(
            Tappable(
              on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
              hover: primary_soft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(height: row_height, child: line(pick(cells))),
              ),
            ),
            12,
          ),
      ]);
    });
  }

  Widget _stock_cell(String ticker, [String name = '']) => Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
        StockLogo(ticker, size: 28),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ticker, style: display_style(size_body, weight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (name.isNotEmpty) Text(name, style: display_style(size_meta, color: muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]);

  Widget _figure_cell(String value, {Color color = ink}) => Text(value, style: _style(size_body, color: color));

  Widget _positions(BuildContext context, Portfolio portfolio) {
    if (portfolio.positions.isEmpty) {
      return const WDiv(className: 'pt-2', child: WText('No open positions. Buy a stock from Markets to start.', className: 'text-body text-muted'));
    }
    final needle = query.text.trim().toLowerCase();
    final rows = [
      for (final position in portfolio.positions)
        _Row(position as Map<String, dynamic>, portfolio.prices[position['ticker']]!, portfolio.equity)
    ].where((row) {
      if (position_filter == 'Gainers' && row.unrealized < 0) return false;
      if (position_filter == 'Losers' && row.unrealized >= 0) return false;
      return needle.isEmpty || row.ticker.toLowerCase().contains(needle) || row.name.toLowerCase().contains(needle);
    }).toList()
      ..sort((a, b) {
        final order = sort_key == 'stock' ? a.ticker.compareTo(b.ticker) : a.sort_value(sort_key).compareTo(b.sort_value(sort_key));
        return sort_down ? -order : order;
      });
    positions_page = clamp_page(rows.length, positions_page);
    final shown = page_items(rows, positions_page);
    return WDiv(className: 'flex flex-col items-stretch', children: [
      ReservedRows(
        height: page_size_default * row_height + 32,
        child: rows.isEmpty
            ? const WDiv(className: 'pt-2', child: WText('No positions match.', className: 'text-body text-muted'))
            : _table(
                context,
                const [
                  ('stock', 'Stock'),
                  ('qty', 'Shares'),
                  ('avg', 'Avg cost'),
                  ('last', 'Last'),
                  ('value', 'Value'),
                  ('weight', 'Weight'),
                  ('unrealized', 'Unrealized'),
                  ('return', 'Return'),
                ],
                [
                  for (final row in shown)
                    (
                      row.ticker,
                      [
                        _stock_cell(row.ticker, row.name),
                        _figure_cell('${row.qty}'),
                        _figure_cell(usd(row.avg_cost)),
                        _figure_cell(usd(row.price)),
                        _figure_cell(usd(row.value)),
                        _figure_cell(percent(row.weight, 1)),
                        _figure_cell('${arrow(row.unrealized)} ${signed(row.unrealized)}', color: tone(row.unrealized)),
                        _figure_cell(signed_percent(row.change, 1), color: tone(row.unrealized)),
                      ],
                    ),
                ],
                narrow_keep: 2,
                sortable: true,
              ),
      ),
      Pager(total: rows.length, page: positions_page, on_page: (page) => setState(() => positions_page = page)),
    ]);
  }

  bool _in_window(String iso, (String, String)? window) {
    if (window == null) return true;
    final day = ny_day(DateTime.parse(iso));
    return day.compareTo(window.$1) >= 0 && day.compareTo(window.$2) <= 0;
  }

  Widget _history(Map<String, dynamic> data, (String, String)? window) {
    final all_trades = data['trades'] as List<dynamic>, all_orders = data['orders'] as List<dynamic>;
    bool side_ok(dynamic item) => side_filter == 'All' || item['side'] == (side_filter == 'Buys' ? 'buy' : 'sell');
    final trades = [for (final trade in all_trades) if (side_ok(trade) && _in_window(trade['executed_at'] as String, window)) trade];
    final orders = [for (final order in all_orders) if (side_ok(order) && _in_window(order['created_at'] as String, window)) order];
    final total = history_entries(trades, orders).length;
    history_page = clamp_page(total, history_page);
    if (total == 0 && history_entries(all_trades, all_orders).isNotEmpty) {
      return const WDiv(className: 'pt-2', child: WText('No trades in this range.', className: 'text-body text-muted'));
    }
    return TradeHistory(
      trades: trades,
      orders: orders,
      page: history_page,
      on_page: (page) => setState(() => history_page = page),
    );
  }

  Widget _by_ticker(BuildContext context, List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return const WDiv(className: 'pt-2', child: WText('Nothing realized yet. Profit appears here after you sell.', className: 'text-body text-muted'));
    return _table(
      context,
      const [('stock', 'Stock'), ('sells', 'Sells'), ('win_rate', 'Win rate'), ('realized', 'Realized')],
      [
        for (final row in rows)
          (
            row['ticker'] as String,
            [
              _stock_cell(row['ticker'] as String, Api.directory[row['ticker']]?['name'] as String? ?? ''),
              _figure_cell('${row['closed']}'),
              _figure_cell(percent((row['wins'] as num) / (row['closed'] as num), 0)),
              _figure_cell('${arrow(row['realized'] as num)} ${signed(row['realized'] as num)}', color: tone(row['realized'] as num)),
            ],
          ),
      ],
      narrow_keep: 2,
    );
  }
}
