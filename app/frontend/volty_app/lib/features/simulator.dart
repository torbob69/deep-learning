import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/office3d.dart';
import 'stock_detail.dart' show horizons;

// Tanggal pertama yang sudah punya forecast dan κ hasil hitungan (backend menolak yang lebih awal)
final earliest_backtest = DateTime(2026, 1, 12);
const max_stocks = 10;

class _Holding {
  _Holding(this.ticker, String amount) : amount = TextEditingController(text: amount);

  String? ticker;
  final TextEditingController amount;
}

class SimulatorPage extends StatefulWidget {
  const SimulatorPage({super.key});

  @override
  State<SimulatorPage> createState() => _SimulatorPageState();
}

class _SimulatorPageState extends State<SimulatorPage> {
  final holdings = [_Holding('NVDA', '5000'), _Holding('AAPL', '3000'), _Holding('XOM', '2000')];
  var horizon = 21;
  var backtest = false;
  DateTime? start_date;

  var running = false;
  var progress = 0;
  Object? error;
  Map<String, dynamic>? result;
  List<String> result_tickers = [];
  var scene_ready = false;

  String? job_id;
  StreamSubscription<dynamic>? subscription;
  Timer? poll;

  // supaya isian dan adegan tidak dibuat ulang saat lebar layar melewati batas dua kolom
  final form_key = GlobalKey();
  final stage_key = GlobalKey();

  @override
  void dispose() {
    stop_watching();
    for (final holding in holdings) {
      holding.amount.dispose();
    }
    super.dispose();
  }

  void stop_watching() {
    subscription?.cancel();
    poll?.cancel();
    job_id = null;
  }

  String? validate() {
    final tickers = <String>{};
    for (final holding in holdings) {
      if (holding.ticker == null) return 'Pick a stock in every row.';
      if (!tickers.add(holding.ticker!)) return '${holding.ticker} is selected twice.';
      final amount = parse_amount(holding.amount.text);
      if (amount == null || amount > 1000000000) return 'The ${holding.ticker} amount must be between 0 and 1 billion USD.';
    }
    if (backtest && start_date == null) return 'Pick a backtest start date.';
    return null;
  }

  Future<void> run() async {
    final problem = validate();
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    stop_watching();
    setState(() {
      running = true;
      progress = 0;
      error = null;
      result = null;
    });
    final tickers = [for (final holding in holdings) holding.ticker!];
    try {
      final response = await Api.post('/simulations', {
        'client_id': Api.client_id,
        'type': backtest ? 'backtest' : 'forward',
        'portfolio': [
          for (final holding in holdings) {'ticker': holding.ticker, 'usd': parse_amount(holding.amount.text)},
        ],
        'horizon_days': horizon,
        'scenarios': 5000,
        if (backtest) 'start_date': start_date!.toIso8601String().substring(0, 10),
      });
      if (!mounted) return;
      watch(response['job_id'] as String, tickers);
    } catch (e) {
      finish(error: e);
    }
  }

  /// Progress lewat WebSocket; polling tetap jalan sebagai cadangan.
  void watch(String id, List<String> tickers) {
    job_id = id;
    result_tickers = tickers;
    var failures = 0;
    final deadline = DateTime.now().add(const Duration(minutes: 3));

    Future<void> check() async {
      try {
        final job = await Api.get('/simulations/$id');
        if (!mounted || job_id != id) return;
        failures = 0;
        if (job['status'] == 'done') {
          show_result(job['result'] as Map<String, dynamic>);
        } else if (job['status'] == 'failed') {
          finish(error: english_error(job['error'] as String? ?? 'simulasi gagal dijalankan'));
        } else if (DateTime.now().isAfter(deadline)) {
          finish(error: 'The simulation is still not done after 3 minutes. Please try again later.');
        } else if ((job['progress'] as int) > progress) {
          setState(() => progress = job['progress'] as int);
        }
      } catch (e) {
        if (mounted && job_id == id && ++failures >= 3) finish(error: e);
      }
    }

    subscription = Api.events(['sim:$id']).listen((event) {
      if (event['type'] == 'sim.progress') {
        final value = event['data']['progress'] as int;
        if (value > progress) setState(() => progress = value);
      } else if (event['type'] == 'sim.done') {
        check();
      }
    });
    poll = Timer.periodic(const Duration(seconds: 2), (_) => check());
  }

  /// Di web, bot di adegan 3D bekerja sebentar lagi sebelum hasil ditampilkan.
  Future<void> show_result(Map<String, dynamic> data) async {
    stop_watching();
    if (kIsWeb && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => progress = 100);
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    finish(result: data);
  }

  void finish({Map<String, dynamic>? result, Object? error}) {
    stop_watching();
    if (!mounted) return;
    setState(() {
      running = false;
      this.result = result;
      this.error = error;
    });
  }

  Future<void> pick_date() async {
    final yesterday = DateUtils.dateOnly(DateTime.now().subtract(const Duration(days: 1)));
    bool is_weekday(DateTime day) => day.weekday <= DateTime.friday;
    var initial = start_date ?? yesterday.subtract(const Duration(days: 120));
    if (initial.isBefore(earliest_backtest)) initial = earliest_backtest;
    while (!is_weekday(initial)) {
      initial = initial.add(const Duration(days: 1));
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: earliest_backtest,
      lastDate: yesterday,
      selectableDayPredicate: is_weekday,
      helpText: 'Start date',
    );
    if (picked != null && mounted) setState(() => start_date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final form = Panel(
      key: form_key,
      title: 'Your portfolio',
      child: Loader<List<dynamic>>(load: Api.stocks, builder: _form),
    );
    // di layar lebar hasil dan progres ada di layar adegan 3D; panel teks hanya cadangan
    List<Widget> output(bool wide) {
      final on_screen = wide && kIsWeb && scene_ready;
      return [
        _Stage(
          key: stage_key,
          running: running,
          progress: progress,
          result: result == null ? null : {...result!, 'tickers': result_tickers},
          large: on_screen && result != null,
          on_ready: () => setState(() => scene_ready = true),
        ),
        if (running && !on_screen)
          Semantics(
            liveRegion: true,
            child: Row(spacing: 12, children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              Flexible(child: Text('Running simulation… $progress%')),
            ]),
          ),
        if (result != null && !on_screen) SimulationResult(result!, result_tickers),
      ];
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      const PageTitle('Simulator'),
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 32, children: [
            SizedBox(width: 460, child: form),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: output(true))),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          // isian selebar halaman penuh terasa kosong dan susah dibaca
          Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: form)),
          ...output(false),
        ]);
      }),
    ]);
  }

  /// Satu baris kalau muat; di HP nominal turun ke baris kedua supaya tidak terpotong.
  Widget _holding_row(List<dynamic> stocks, _Holding holding, bool one_row) {
    final picker = Semantics(
        label: 'Stock',
        child: TickerField(
            stocks: stocks, value: holding.ticker, on_selected: (value) => setState(() => holding.ticker = value)));
    final amount = Semantics(
      label: 'Amount (USD)',
      child: TextField(
        controller: holding.amount,
        textAlign: TextAlign.right,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'Amount (USD)', prefixText: 'USD '),
      ),
    );
    final remove = SizedBox(
      width: 48,
      child: IconButton(
        tooltip: 'Remove stock',
        icon: const Icon(Icons.close),
        onPressed: holdings.length == 1
            ? null
            : () {
                setState(() => holdings.remove(holding));
                WidgetsBinding.instance.addPostFrameCallback((_) => holding.amount.dispose());
              },
      ),
    );
    final logo = holding.ticker == null ? const SizedBox(width: 32) : StockLogo(holding.ticker!, size: 32);

    if (one_row) {
      return Row(spacing: 8, children: [logo, Expanded(flex: 3, child: picker), Expanded(flex: 2, child: amount), remove]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(spacing: 8, children: [
        Row(spacing: 8, children: [logo, Expanded(child: picker), remove]),
        Padding(padding: const EdgeInsets.only(left: 40, right: 56), child: amount),
      ]),
    );
  }

  /// Total modal dan porsi tiap saham.
  Widget _composition(BuildContext context) {
    final parts = [
      for (final holding in holdings)
        if (holding.ticker != null && parse_amount(holding.amount.text) != null)
          (holding.ticker!, parse_amount(holding.amount.text)!),
    ];
    final total = parts.fold(0.0, (sum, part) => sum + part.$2);
    if (total == 0) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Wrap(spacing: 16, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text('Total ${usd(total, 0)}', style: display_style(size_heading)),
      for (final (ticker, amount) in parts) Text('$ticker ${percent(amount / total, 0)}', style: text.bodySmall!.copyWith(color: ink)),
    ]);
  }

  Widget _form(BuildContext context, List<dynamic> stocks) {
    final header = Theme.of(context).textTheme.labelSmall;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      LayoutBuilder(builder: (context, constraints) {
        final one_row = constraints.maxWidth >= 400;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          // judul kolom hanya saat saham dan nominal sebaris
          if (one_row)
            Row(spacing: 8, children: [
              const SizedBox(width: 32),
              Expanded(flex: 3, child: Text('Stock', style: header)),
              Expanded(flex: 2, child: Text('Amount', style: header)),
              const SizedBox(width: 48),
            ]),
          for (final holding in holdings)
            KeyedSubtree(key: ObjectKey(holding), child: _holding_row(stocks, holding, one_row)),
        ]);
      }),
      if (holdings.length < max_stocks)
        TextButton.icon(
            onPressed: () => setState(() => holdings.add(_Holding(null, '1000'))),
            icon: const Icon(Icons.add),
            label: const Text('Add stock')),
      _composition(context),
      const Divider(height: 16, color: border),
      Wrap(spacing: 8, children: [
        for (final entry in horizons.entries)
          TextTab(entry.value, selected: horizon == entry.key, on_tap: () => setState(() => horizon = entry.key)),
      ]),
      Wrap(spacing: 8, children: [
        TextTab('From today', selected: !backtest, on_tap: () => setState(() => backtest = false)),
        TextTab('Backtest a past date', selected: backtest, on_tap: () => setState(() => backtest = true)),
      ]),
      if (backtest)
        TextButton.icon(
            onPressed: pick_date,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(start_date == null ? 'Pick a start date' : date_label(start_date!.toIso8601String()))),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: running ? null : run, child: Text(running ? 'Running…' : 'Run 5,000 scenarios')),
        ),
      ),
      if (error != null) ErrorBox(error!),
    ]);
  }
}

/// Adegan 3D "lantai bursa"; hanya di web.
class _Stage extends StatelessWidget {
  const _Stage(
      {super.key, required this.running, required this.progress, this.result, required this.large, required this.on_ready});

  final bool running;
  final int progress;
  final Map<String, dynamic>? result;

  /// Lebih tinggi saat layarnya memuat hasil, supaya teksnya terbaca.
  final bool large;
  final VoidCallback on_ready;

  /// Ringkasan untuk pembaca layar; teks di dalam kanvas tidak bisa dibacanya.
  String? get summary {
    if (result == null) return null;
    final metrics = result!['metrics'] as Map<String, dynamic>;
    return 'Simulation result. Median ${usd(metrics['median_final'] as num, 0)} from '
        '${usd(metrics['start_value'] as num, 0)}. Chance of loss ${percent(metrics['prob_loss'] as num)}, '
        'VaR 95% ${percent(metrics['var_95'] as num)}, CVaR 95% ${percent(metrics['cvar_95'] as num)}, '
        'max drawdown ${percent(metrics['median_max_drawdown'] as num)}.';
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      label: summary,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          height: large ? 540 : 360,
          child: Office3d(running: running, progress: progress, result: result, on_ready: on_ready),
        ),
      ),
    );
  }
}

class SimulationResult extends StatelessWidget {
  const SimulationResult(this.result, this.tickers, {super.key});

  final Map<String, dynamic> result;
  final List<String> tickers;

  List<double> _values(dynamic list) => [for (final value in list as List) (value as num).toDouble()];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fan = result['fan'] as Map<String, dynamic>;
    final metrics = result['metrics'] as Map<String, dynamic>;
    final actual = result['actual'] as Map<String, dynamic>?;
    final median = _values(fan['p50']);
    final days = median.length - 1;
    final contributions = _values(metrics['risk_contribution']);
    String dollars(double value) => usd(value, 0);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      Panel(
        title: 'Simulation results',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          FittedBox(
              child: Text(usd(metrics['median_final'] as num, 0),
                  style: display_style(size_hero,
                      color: (metrics['median_final'] as num) >= (metrics['start_value'] as num) ? gain : loss))),
          Text(
              'Over $days trading days, the median portfolio is ${usd(metrics['median_final'] as num, 0)} from '
              '${usd(metrics['start_value'] as num, 0)} invested, with a ${percent(metrics['prob_loss'] as num, 0)} chance of loss.',
              style: text.titleLarge!.copyWith(fontWeight: FontWeight.w400, height: 1.4)),
          if (actual != null)
            Text('The actual result was ${usd(_values(actual['values']).last, 0)}, at percentile '
                '${(actual['percentile'] as num).round()} of all scenarios.'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 640 ? 5 : (constraints.maxWidth >= 420 ? 3 : 2);
              final width = ((constraints.maxWidth - 16 * (columns - 1)) / columns).floorToDouble();
              return Wrap(spacing: 16, runSpacing: 16, children: [
                for (final metric in [
                  Metric('Median final value', usd(metrics['median_final'] as num, 0)),
                  Metric('Chance of loss', percent(metrics['prob_loss'] as num)),
                  Metric('VaR 95%', percent(metrics['var_95'] as num), note: 'Loss at the worst 5% line'),
                  Metric('CVaR 95%', percent(metrics['cvar_95'] as num), note: 'Average loss in the worst 5%'),
                  Metric('Max drawdown', percent(metrics['median_max_drawdown'] as num), note: 'Median of all scenarios'),
                ])
                  SizedBox(width: width, child: metric),
              ]);
            }),
          ),
          Chart(
            description: 'Fan chart of portfolio value',
            height: 280,
            x_labels: [for (var i = 0; i <= days; i++) i == 0 ? 'Start' : 'Day $i'],
            bands: [
              Band('90% range', _values(fan['p5']), _values(fan['p95']), primary_strong.withValues(alpha: 0.22)),
              Band('50% range', _values(fan['p25']), _values(fan['p75']), primary_strong.withValues(alpha: 0.45)),
            ],
            series: [
              Series('Median', median, primary_strong),
              if (actual != null) Series('Actual', _values(actual['values']), ink),
            ],
            format: dollars,
          ),
        ]),
      ),
      Panel(
        title: 'Risk contribution',
        subtitle: 'Share of the loss in the worst 5% of scenarios',
        child: contributions.every((value) => value == 0)
            ? const Text('No risk contribution.')
            : Column(spacing: 12, children: [
                for (var i = 0; i < contributions.length && i < tickers.length; i++)
                  Row(spacing: 12, children: [
                    StockLogo(tickers[i], size: 32),
                    SizedBox(width: 56, child: Text(tickers[i], style: text.titleMedium)),
                    Expanded(
                      child: Text(
                          contributions[i] < 0
                              ? 'Hedge: rises when the portfolio falls'
                              : Api.directory[tickers[i]]?['name'] as String? ?? '',
                          style: text.bodySmall),
                    ),
                    SizedBox(
                        width: 64,
                        child: Text(percent(contributions[i], 0),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontFeatures: tabular))),
                  ]),
              ]),
      ),
    ]);
  }
}
