import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../widgets/glass.dart';
import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart' show load_quotes;
import '../widgets/office3d.dart';
import 'stock_detail.dart' show horizons;
import '../widgets/skeleton.dart';
import '../widgets/solar_icon.dart';

// Tanggal pertama yang sudah punya forecast dan κ hasil hitungan (backend menolak yang lebih awal)
final earliest_backtest = DateTime(2026, 1, 12);
const max_stocks = 10;

/// Isian dari monitor 3D (pesan iframe): bentuk yang tidak dikenal ditolak seluruhnya.
({List<(String, String)> holdings, int horizon, bool backtest, DateTime? start_date})? parse_draft(String json) {
  try {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final holdings = [
      for (final item in data['holdings'] as List) ((item as Map)['ticker'] as String, item['usd'] as String),
    ];
    final horizon = data['horizon'] as int;
    final bad_row = holdings.any((row) => !RegExp(r'^[A-Z.\-]{1,10}$').hasMatch(row.$1) || row.$2.length > 20);
    if (holdings.length > max_stocks || !horizons.containsKey(horizon) || bad_row) return null;
    return (
      holdings: holdings,
      horizon: horizon,
      backtest: data['backtest'] as bool,
      start_date: DateTime.tryParse(data['start_date'] as String),
    );
  } catch (_) {
    return null;
  }
}

class _Holding {
  _Holding(this.ticker, String amount) : amount = TextEditingController(text: amount);

  String? ticker;
  final TextEditingController amount;
}

class SimulatorPage extends StatefulWidget {
  const SimulatorPage({super.key, this.initial_holdings});

  /// Dari akun latihan: (ticker, USD), paling banyak 10.
  final List<(String, double)>? initial_holdings;

  @override
  State<SimulatorPage> createState() => _SimulatorPageState();
}

class _SimulatorPageState extends State<SimulatorPage> {
  late final holdings = widget.initial_holdings == null
      ? [_Holding('NVDA', '5000'), _Holding('AAPL', '3000'), _Holding('XOM', '2000')]
      : [for (final row in widget.initial_holdings!) _Holding(row.$1, row.$2.toStringAsFixed(0))];
  var horizon = 21;
  var backtest = false;
  DateTime? start_date;

  var running = false;
  var progress = 0;
  Object? error;
  Map<String, dynamic>? result;
  List<String> result_tickers = [];
  var scene_ready = false;
  var scene_failed = false;
  // tinggi adegan dikunci per lebar, supaya keyboard HP tidak mengecilkan monitor saat mengetik
  var stage_size = Size.zero;
  String? market;
  Timer? scene_timeout;

  String? job_id;
  StreamSubscription<dynamic>? subscription;
  Timer? poll;

  // supaya isian dan adegan tidak dibuat ulang saat lebar layar melewati batas dua kolom
  final form_key = GlobalKey();
  final stage_key = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (!scene_supported) return;
    // kalau adegan tidak pernah siap (WebGL atau skrip gagal), isian biasa yang dipakai
    scene_timeout = Timer(const Duration(seconds: 25), () {
      if (mounted && !scene_ready) setState(() => scene_failed = true);
    });
    load_market();
  }

  Future<void> load_market() async {
    try {
      final quotes = await load_quotes();
      if (!mounted) return;
      setState(() => market = jsonEncode([
            for (final quote in quotes)
              {
                'ticker': quote.ticker,
                'name': Api.directory[quote.ticker]?['name'] ?? quote.ticker,
                'closes': quote.closes,
                'days': [for (final day in quote.days) short_date(day)],
              },
          ]));
    } catch (_) {
      if (mounted) setState(() => scene_failed = true);
    }
  }

  Map<String, dynamic> draft() => {
        'draft': {
          'holdings': [
            for (final holding in holdings)
              if (holding.ticker != null) {'ticker': holding.ticker, 'usd': holding.amount.text},
          ],
          'horizon': horizon,
          'backtest': backtest,
          'start_date': start_date?.toIso8601String().substring(0, 10) ?? '',
        },
        'horizons': {for (final entry in horizons.entries) '${entry.key}': entry.value},
      };

  void apply_draft(String json) {
    final next = parse_draft(json);
    if (next == null) return;
    final old = List.of(holdings);
    setState(() {
      holdings
        ..clear()
        ..addAll([for (final (ticker, amount) in next.holdings) _Holding(ticker, amount)]);
      horizon = next.horizon;
      backtest = next.backtest;
      start_date = next.start_date;
      error = null;
    });
    // controller lama dibuang setelah isian yang memakainya hilang
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final holding in old) {
        holding.amount.dispose();
      }
    });
  }

  @override
  void dispose() {
    scene_timeout?.cancel();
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
    if (holdings.isEmpty) return 'Add at least one stock.';
    final tickers = <String>{};
    for (final holding in holdings) {
      if (holding.ticker == null) return 'Pick a stock in every row.';
      if (!tickers.add(holding.ticker!)) return '${holding.ticker} is selected twice.';
      final amount = parse_amount(holding.amount.text);
      if (amount == null || amount > 1000000000) return 'The ${holding.ticker} amount must be between 0 and 1 billion USD.';
    }
    if (backtest) {
      final day = start_date;
      if (day == null) return 'Pick a backtest start date.';
      if (day.isBefore(earliest_backtest) || !day.isBefore(DateUtils.dateOnly(DateTime.now()))) {
        return 'Pick a start date between 12 Jan 2026 and yesterday.';
      }
      if (day.weekday > DateTime.friday) return 'The market is closed on weekends. Pick a weekday.';
    }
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
    if (scene_supported && scene_animated && !MediaQuery.disableAnimationsOf(context)) {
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
    final picked = await show_glass_date_picker(
      context,
      initial_date: initial,
      first_date: earliest_backtest,
      last_date: yesterday,
      selectable_day_predicate: is_weekday,
      help_text: 'Start date',
    );
    if (picked != null && mounted) setState(() => start_date = picked);
  }

  @override
  Widget build(BuildContext context) {
    // di HP halaman ini tanpa jarak tepi (lihat Shell), jadi judul dan form cadangan memberi jaraknya sendiri
    final phone = MediaQuery.sizeOf(context).width < 700;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: phone ? 8 : 16, children: [
      WDiv(className: phone ? 'px-4' : 'px-0', child: const PageTitle('Simulator')),
      // di web, Android, dan iOS seluruh interaksi (isian, progres, hasil) ada di satu monitor utama dalam adegan
      if (scene_supported && !scene_failed)
        _stage(context)
      else
        WDiv(className: phone ? 'px-4 pb-6' : 'px-0 pb-0', child: _plain(context)),
    ]);
  }

  /// Cadangan kalau adegan tidak bisa ditampilkan.
  Widget _plain(BuildContext context) {
    final form = Panel(
      key: form_key,
      title: 'Your portfolio',
      child: Loader<List<dynamic>>(load: Api.stocks, builder: _form, skeleton: Skeleton.rows(3)),
    );
    final output = [
      if (running)
        Semantics(
          liveRegion: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            WText('Running simulation… $progress%', className: 'text-body text-ink'),
            Skeleton.block(180),
          ]),
        ),
      if (result != null) SimulationResult(result!, result_tickers),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 900) {
        return WDiv(className: 'flex flex-row items-start gap-8', children: [
          WDiv(className: 'w-[460px]', child: form),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: output)),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        // isian selebar halaman penuh terasa kosong dan susah dibaca
        Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: form)),
        ...output,
      ]);
    });
  }

  Widget _stage(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final phone = screen.width < 700;
    // inset asli layar; di sini MediaQuery sudah dipotong SafeArea milik Shell
    final insets = MediaQueryData.fromView(View.of(context)).padding;
    // tinggi tetap selama dipakai, supaya adegan tidak melompat saat hasil keluar
    // HP: sampai tepi bawah layar, di bawah pita harga (46) dan judul (48), plus jarak 16 dan 8
    final height = phone
        ? (screen.height - insets.top - 118).clamp(440.0, 1100.0)
        : (screen.height - 230).clamp(520.0, 700.0);
    if (screen.width != stage_size.width || height > stage_size.height) stage_size = Size(screen.width, height);
    final summary = result == null ? null : result_summary(result!);
    return Semantics(
      liveRegion: true,
      label: running ? 'Running simulation' : summary,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(phone ? 0 : radius),
        child: SizedBox(
          height: stage_size.height,
          child: Office3d(
            key: stage_key,
            // bagian bawah adegan yang tertutup bar: monitor berhenti di atasnya
            inset: phone ? 56 + insets.bottom + 24 : 0,
            running: running,
            progress: progress,
            result: result == null ? null : {...result!, 'tickers': result_tickers},
            error: error?.toString(),
            draft: draft,
            market: market,
            on_ready: () => setState(() => scene_ready = true),
            on_failed: () => setState(() => scene_failed = true),
            on_draft: apply_draft,
            on_run: run,
          ),
        ),
      ),
    );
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
    final remove = WDiv(
      className: 'w-12',
      child: IconButton(
        tooltip: 'Remove stock',
        icon: const SolarIcon('close-circle'),
        onPressed: holdings.length == 1
            ? null
            : () {
                setState(() => holdings.remove(holding));
                WidgetsBinding.instance.addPostFrameCallback((_) => holding.amount.dispose());
              },
      ),
    );
    final logo = holding.ticker == null ? WDiv(className: 'w-8') : StockLogo(holding.ticker!, size: 32);

    if (one_row) {
      return WDiv(className: 'flex flex-row items-center gap-2', children: [logo, Expanded(flex: 3, child: picker), Expanded(flex: 2, child: amount), remove]);
    }
    return WDiv(
      className: 'flex flex-col gap-2 pb-2',
      children: [
        WDiv(className: 'flex flex-row items-center gap-2', children: [logo, Expanded(child: picker), remove]),
        WDiv(className: 'pl-10 pr-14', child: amount),
      ],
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
    return WDiv(className: 'wrap items-center gap-x-4 gap-y-1', children: [
      Text('Total ${usd(total, 0)}', style: display_style(size_heading)),
      for (final (ticker, amount) in parts) WText('$ticker ${percent(amount / total, 0)}', className: 'text-meta text-ink'),
    ]);
  }

  Widget _form(BuildContext context, List<dynamic> stocks) {
    return WDiv(className: 'flex flex-col items-start gap-2', children: [
      LayoutBuilder(builder: (context, constraints) {
        final one_row = constraints.maxWidth >= 400;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          // judul kolom hanya saat saham dan nominal sebaris
          if (one_row)
            WDiv(className: 'flex flex-row items-center gap-2', children: [
              WDiv(className: 'w-8'),
              Expanded(flex: 3, child: const WText('Stock', className: 'text-meta font-medium text-muted')),
              Expanded(flex: 2, child: const WText('Amount', className: 'text-meta font-medium text-muted')),
              WDiv(className: 'w-12'),
            ]),
          for (final holding in holdings)
            KeyedSubtree(key: ObjectKey(holding), child: _holding_row(stocks, holding, one_row)),
        ]);
      }),
      if (holdings.length < max_stocks)
        TextButton.icon(
            onPressed: () => setState(() => holdings.add(_Holding(null, '1000'))),
            icon: const SolarIcon('add-circle'),
            label: const Text('Add stock')),
      _composition(context),
      WDiv(className: 'h-2'),
      WDiv(className: 'wrap gap-x-2', children: [
        for (final entry in horizons.entries)
          TextTab(entry.value, selected: horizon == entry.key, on_tap: () => setState(() => horizon = entry.key)),
      ]),
      WDiv(className: 'wrap gap-x-2', children: [
        TextTab('From today', selected: !backtest, on_tap: () => setState(() => backtest = false)),
        TextTab('Backtest a past date', selected: backtest, on_tap: () => setState(() => backtest = true)),
      ]),
      if (backtest)
        TextButton.icon(
            onPressed: pick_date,
            icon: const SolarIcon('calendar', size: 18),
            label: Text(start_date == null ? 'Pick a start date' : date_label(start_date!.toIso8601String()))),
      WDiv(
        className: 'w-full pt-2',
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: running ? null : run, child: Text(running ? 'Running…' : 'Run 5,000 scenarios')),
        ),
      ),
      if (error != null) ErrorBox(error!),
    ]);
  }
}

/// Ringkasan untuk pembaca layar; hasil di monitor utama digambar di kanvas, yang tidak bisa dibacanya.
String result_summary(Map<String, dynamic> result) {
  final metrics = result['metrics'] as Map<String, dynamic>;
  return 'Simulation result. Median ${usd(metrics['median_final'] as num, 0)} from '
      '${usd(metrics['start_value'] as num, 0)}. Chance of loss ${percent(metrics['prob_loss'] as num)}, '
      'VaR 95% ${percent(metrics['var_95'] as num)}, CVaR 95% ${percent(metrics['cvar_95'] as num)}, '
      'max drawdown ${percent(metrics['median_max_drawdown'] as num)}.';
}

class SimulationResult extends StatelessWidget {
  const SimulationResult(this.result, this.tickers, {super.key});

  final Map<String, dynamic> result;
  final List<String> tickers;

  List<double> _values(dynamic list) => [for (final value in list as List) (value as num).toDouble()];

  @override
  Widget build(BuildContext context) {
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
        child: WDiv(className: 'flex flex-col items-start gap-2', children: [
          FittedBox(
              child: Text(usd(metrics['median_final'] as num, 0),
                  style: display_style(size_hero,
                      color: (metrics['median_final'] as num) >= (metrics['start_value'] as num) ? gain_text : loss_text))),
          WText(
              'Over $days trading days, the median portfolio is ${usd(metrics['median_final'] as num, 0)} from '
              '${usd(metrics['start_value'] as num, 0)} invested, with a ${percent(metrics['prob_loss'] as num, 0)} chance of loss.',
              className: 'text-heading font-normal text-ink leading-snug'),
          if (actual != null)
            WText('The actual result was ${usd(_values(actual['values']).last, 0)}, at percentile '
                '${(actual['percentile'] as num).round()} of all scenarios.', className: 'text-body text-ink'),
          WDiv(
            className: 'py-3',
            child: LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 640 ? 5 : (constraints.maxWidth >= 420 ? 3 : 2);
              final width = ((constraints.maxWidth - 16 * (columns - 1)) / columns).floorToDouble();
              return WDiv(className: 'wrap gap-4', children: [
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
            ? const WText('No risk contribution.', className: 'text-body text-ink')
            : WDiv(className: 'flex flex-col gap-3', children: [
                for (var i = 0; i < contributions.length && i < tickers.length; i++)
                  WDiv(className: 'flex flex-row items-center gap-3', children: [
                    StockLogo(tickers[i], size: 32),
                    WDiv(className: 'w-14', child: WText(tickers[i], className: 'text-body font-medium text-ink')),
                    WDiv(
                      className: 'flex-1',
                      child: WText(
                          contributions[i] < 0
                              ? 'Hedge: rises when the portfolio falls'
                              : Api.directory[tickers[i]]?['name'] as String? ?? '',
                          className: 'text-meta text-muted'),
                    ),
                    WDiv(
                        className: 'w-16',
                        child: Text(percent(contributions[i], 0),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontFeatures: tabular))),
                  ]),
              ]),
      ),
    ]);
  }
}
