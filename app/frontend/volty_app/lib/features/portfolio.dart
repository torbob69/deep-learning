import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/auth.dart';
import '../data/format.dart';
import '../data/paper.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/skeleton.dart';
import '../widgets/stock_extras.dart' show EquityCurve;

String signed(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

Color tone(num value) => value >= 0 ? gain_text : loss_text;

String signed_percent(num fraction, [int digits = 1]) => '${fraction >= 0 ? '+' : '−'}${percent(fraction.abs(), digits)}';

/// Laporan kinerja akun latihan: nilai, kurva, statistik trade dan hari, posisi, dan laba per saham.
class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  StreamSubscription<dynamic>? subscription;
  String? watching;
  var refresh = 0;

  @override
  void initState() {
    super.initState();
    Auth.instance.user.addListener(reload);
  }

  @override
  void dispose() {
    Auth.instance.user.removeListener(reload);
    subscription?.cancel();
    super.dispose();
  }

  void reload() {
    if (mounted) setState(() => refresh++);
  }

  /// Satu sinyal acak per akun; setiap sinyal memuat ulang halaman lewat REST.
  void watch(String? token) {
    if (token == null || token == watching) return;
    watching = token;
    subscription?.cancel();
    subscription = Api.events(['account:$token']).listen((_) => reload());
  }

  Future<Map<String, dynamic>> load() async {
    await Api.stocks();
    try {
      final data = await Future.wait<dynamic>([Paper.account(), Paper.performance()]);
      watch((data[0] as Map<String, dynamic>)['notify'] as String?);
      return {'account': data[0], 'performance': data[1]};
    } on ApiError catch (error) {
      if (error.status != 401) rethrow;
      return {'account': null};
    }
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
      const PageTitle('Portfolio'),
      Loader<Map<String, dynamic>>(
        refresh: refresh,
        skeleton: Skeleton.block(320),
        load: load,
        builder: (context, data) {
          final account = data['account'] as Map<String, dynamic>?;
          if (account == null) return _signed_out(context);
          return _report(context, account, data['performance'] as Map<String, dynamic>);
        },
      ),
    ]);
  }

  Widget _signed_out(BuildContext context) => WDiv(className: 'flex flex-col items-start gap-2', children: [
        const WText('Sign in to see how your practice portfolio is doing.', className: 'text-body text-ink'),
        TextButton(onPressed: () => Navigator.pushNamed(context, '/sign-in'), child: const Text('Sign in')),
      ]);

  Widget _report(BuildContext context, Map<String, dynamic> account, Map<String, dynamic> performance) {
    final positions = [for (final row in account['positions'] as List) row as Map<String, dynamic>];
    final equity = (account['equity'] as num).toDouble();
    final initial = (account['initial_cash'] as num).toDouble();
    final pnl = (account['pnl'] as num).toDouble();
    final cash = (account['cash'] as num).toDouble();
    final unrealized = positions.fold<double>(0, (sum, row) => sum + (row['unrealized'] as num).toDouble());
    final realized = (account['realized_pnl'] as num).toDouble();
    return WDiv(className: 'flex flex-col items-stretch gap-6', children: [
      Wrap(spacing: 40, runSpacing: 16, children: [
        Metric('Total value', usd(equity)),
        Metric('Total return', signed(pnl), color: tone(pnl), note: signed_percent(initial == 0 ? 0 : pnl / initial, 2)),
        Metric('Cash', usd(cash)),
        Metric('Invested', usd(equity - cash)),
        Metric('Unrealized', signed(unrealized), color: tone(unrealized), note: 'open positions'),
        Metric('Realized', signed(realized), color: tone(realized), note: 'closed sells'),
      ]),
      Panel(title: 'Portfolio value', subtitle: 'Cash plus shares at each day’s close', child: EquityCurve(refresh: refresh)),
      Panel(
        title: 'Performance',
        subtitle: 'From every sell and every trading day since the start',
        child: _stats(performance),
      ),
      Panel(title: 'Positions', child: _positions(context, positions, equity)),
      Panel(
        title: 'Profit by stock',
        subtitle: 'Realized from sells, best first',
        child: _by_ticker(context, [for (final row in performance['by_ticker'] as List) row as Map<String, dynamic>]),
      ),
    ]);
  }

  Widget _stats(Map<String, dynamic> performance) {
    final trades = performance['trades'] as Map<String, dynamic>;
    final days = performance['days'] as Map<String, dynamic>;
    final drawdown = days['drawdown'] as Map<String, dynamic>;
    final best = trades['best'] as Map<String, dynamic>?, worst = trades['worst'] as Map<String, dynamic>?;
    final best_day = days['best'] as Map<String, dynamic>?, worst_day = days['worst'] as Map<String, dynamic>?;
    final win_rate = trades['win_rate'] as num?;
    final avg_win = trades['avg_win'] as num?, avg_loss = trades['avg_loss'] as num?, factor = trades['profit_factor'] as num?;
    String trade_note(Map<String, dynamic>? trade) => trade == null ? '' : '${trade['ticker']}, ${short_date(trade['day'] as String)}';
    String day_note(Map<String, dynamic>? day) => day == null ? '' : date_label(day['day'] as String);
    if ((trades['closed'] as int) == 0) {
      return const WText('Sell some shares and your win rate, average win and loss, and best and worst trades appear here.',
          className: 'text-body text-muted');
    }
    return Wrap(spacing: 40, runSpacing: 16, children: [
      Metric('Win rate', win_rate == null ? '–' : percent(win_rate, 0), note: '${trades['wins']} of ${trades['closed']} sells made money'),
      Metric('Average win', avg_win == null ? '–' : signed(avg_win), color: avg_win == null ? ink : gain_text),
      Metric('Average loss', avg_loss == null ? '–' : signed(avg_loss), color: avg_loss == null ? ink : loss_text),
      Metric('Profit factor', factor == null ? '–' : number(factor), note: 'wins ÷ losses'),
      if (best != null) Metric('Best trade', signed(best['pnl'] as num), color: tone(best['pnl'] as num), note: trade_note(best)),
      if (worst != null) Metric('Worst trade', signed(worst['pnl'] as num), color: tone(worst['pnl'] as num), note: trade_note(worst)),
      if (best_day != null)
        Metric('Best day', signed_percent(best_day['change'] as num, 2), color: tone(best_day['change'] as num), note: day_note(best_day)),
      if (worst_day != null)
        Metric('Worst day', signed_percent(worst_day['change'] as num, 2), color: tone(worst_day['change'] as num), note: day_note(worst_day)),
      Metric(
        'Biggest drop',
        (drawdown['depth'] as num) == 0 ? '–' : signed_percent(-(drawdown['depth'] as num), 1),
        color: (drawdown['depth'] as num) == 0 ? ink : loss_text,
        note: drawdown['peak_day'] == null || (drawdown['depth'] as num) == 0
            ? 'from a peak to a low'
            : '${short_date(drawdown['peak_day'] as String)} to ${short_date(drawdown['trough_day'] as String)}',
      ),
      Metric('Trades', '${performance['trade_count']}', note: 'buys and sells'),
    ]);
  }

  /// Satu tabel untuk dua daftar: kolom terakhir kanan, kolom pertama kiri; di HP hanya kolom yang paling penting.
  Widget _table(BuildContext context, List<String> headers, List<(String, List<Widget>)> rows, {required int narrow_keep}) {
    final heading = display_style(size_meta, weight: FontWeight.w500, color: muted);
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720;
      // di HP: kolom pertama (saham) dan beberapa kolom terakhir
      List<T> pick<T>(List<T> cells) => wide ? cells : [cells.first, ...cells.sublist(cells.length - narrow_keep)];
      Widget line(List<Widget> cells) => Row(children: [
            for (final (index, cell) in cells.indexed)
              Expanded(
                flex: index == 0 ? 3 : 2,
                child: Align(alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight, child: cell),
              ),
          ]);
      return WDiv(className: 'flex flex-col items-stretch', children: [
        WDiv(className: 'pb-2', child: line([for (final label in pick(headers)) Text(label, style: heading)])),
        for (final (ticker, cells) in rows)
          Tappable(
            on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
            child: WDiv(className: 'py-2', child: line(pick(cells))),
          ),
      ]);
    });
  }

  Widget _stock_cell(String ticker) => Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
        StockLogo(ticker, size: 28),
        Flexible(child: WText(ticker, className: 'text-body font-medium text-ink truncate')),
      ]);

  Widget _figure(String value, {Color color = ink}) =>
      Text(value, style: display_style(size_body, color: color).copyWith(fontFeatures: tabular));

  Widget _positions(BuildContext context, List<Map<String, dynamic>> positions, double equity) {
    if (positions.isEmpty) return const WText('No open positions. Buy a stock from Markets to start.', className: 'text-body text-muted');
    return _table(
      context,
      ['Stock', 'Shares', 'Avg cost', 'Last', 'Value', 'Weight', 'Unrealized', 'Return'],
      [
        for (final row in positions)
          (
            row['ticker'] as String,
            [
              _stock_cell(row['ticker'] as String),
              _figure('${row['qty']}'),
              _figure(usd(row['avg_cost'] as num)),
              _figure(usd(row['price'] as num)),
              _figure(usd(row['value'] as num)),
              _figure(equity == 0 ? '–' : percent((row['value'] as num) / equity, 1)),
              _figure(signed(row['unrealized'] as num), color: tone(row['unrealized'] as num)),
              _figure(
                signed_percent((row['unrealized'] as num) / ((row['avg_cost'] as num) * (row['qty'] as num)), 1),
                color: tone(row['unrealized'] as num),
              ),
            ],
          ),
      ],
      narrow_keep: 2,
    );
  }

  Widget _by_ticker(BuildContext context, List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return const WText('Nothing realized yet. Profit appears here after you sell.', className: 'text-body text-muted');
    return _table(
      context,
      ['Stock', 'Sells', 'Win rate', 'Realized'],
      [
        for (final row in rows)
          (
            row['ticker'] as String,
            [
              _stock_cell(row['ticker'] as String),
              _figure('${row['closed']}'),
              _figure(percent((row['wins'] as num) / (row['closed'] as num), 0)),
              _figure(signed(row['realized'] as num), color: tone(row['realized'] as num)),
            ],
          ),
      ],
      narrow_keep: 2,
    );
  }
}
