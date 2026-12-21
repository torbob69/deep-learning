import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/compare.dart';
import '../widgets/day_news.dart';
import '../widgets/glass_bar.dart';
import '../widgets/intraday_chart.dart';
import '../widgets/logo.dart';
import '../widgets/order_ticket.dart';
import '../widgets/market.dart';
import '../widgets/price_chart.dart';
import '../widgets/stock_extras.dart';
import '../widgets/skeleton.dart';
import '../widgets/trading.dart';
import '../widgets/solar_icon.dart';

const horizons = {1: '1 day', 5: '1 week', 10: '2 weeks', 21: '1 month', 63: '3 months'};
const profile_labels = {'conservative': 'Conservative', 'moderate': 'Moderate', 'aggressive': 'Aggressive'};
const side_tabs = ['News', 'Price range', 'Stop-loss'];

/// Judul tab punya padding 10 px (px-2.5), jadi isi tab digeser sebesar itu supaya sejajar dengan teks judul.
const side_tab_inset = 10.0;
// rentang di chart ikut menentukan horizon forecast (hari bursa)
const preset_horizons = {'1D': 1, '1W': 5, '1M': 21, '3M': 63};

class StockDetailPage extends StatefulWidget {
  const StockDetailPage(this.ticker, {super.key});

  final String ticker;

  @override
  State<StockDetailPage> createState() => _StockDetailPageState();
}

class _StockDetailPageState extends State<StockDetailPage> {
  StreamSubscription<dynamic>? subscription;
  Timer? minute;
  var refresh = 0;

  var tab = 0;
  // saham pembanding; kosong = grafik lilin biasa
  var compared = <String>[];
  // isi tab dibangun saat pertama dibuka lalu dipertahankan (isian stop-loss tidak hilang)
  final visited = {0};
  var horizon = 5;
  var level = 0.8;
  // grafik 5 menit live (1D) atau lilin harian; kedua sumber tidak dicampur dalam satu garis
  var intraday = true;
  late final trading = TradingController(widget.ticker);
  // bar Buy/Sell menggantikan bar navigasi bawah di HP; di layar lebar tombolnya ada di judul
  final bar = OverlayPortalController();
  var daily_preset = '3M';

  late Future<List<Candle>> candles = load_candles();
  late Future<List<dynamic>> ranges = load_ranges();
  late Future<List<dynamic>> day_ranges = load_day_ranges();

  // supaya zoom, tab, dan isian tidak hilang saat tata letak berganti lebar <-> sempit
  final chart_key = GlobalKey();
  final side_key = GlobalKey();

  String get path => '/stocks/${Uri.encodeComponent(widget.ticker)}';

  @override
  void initState() {
    super.initState();
    subscription = Api.events(['news', 'forecast']).listen((_) => setState(() {
          refresh++;
          candles = load_candles();
          ranges = load_ranges();
          day_ranges = load_day_ranges();
        }));
    // saham di luar 50 inti tidak mendapat event harga; harganya dimuat ulang tiap menit seperti poll server
    minute = Timer.periodic(const Duration(seconds: 60), (_) {
      if (extended && mounted) setState(() => refresh++);
    });
  }

  bool get extended => Api.directory[widget.ticker]?['tier'] == 'extended';

  @override
  void dispose() {
    subscription?.cancel();
    minute?.cancel();
    trading.dispose();
    super.dispose();
  }

  Future<dynamic> load_info() async {
    await Api.stocks();
    final info = await Api.get(path) as Map<String, dynamic>;
    Api.remember(info);
    final live = info['live'] as Map<String, dynamic>?;
    if (info['tier'] == 'extended' && live != null) LivePrices.track(LiveQuote.from(live));
    return info;
  }

  /// Nama dan sektor sudah ada di stocks() untuk 50 saham inti; saham lain dicatat dari /stocks/{ticker}.
  Future<List<dynamic>> load_directory() async {
    final stocks = await Api.stocks();
    if (!Api.directory.containsKey(widget.ticker)) {
      try {
        await Api.detail(widget.ticker);
      } catch (_) {
        // tanpa nama, judulnya hanya menampilkan ticker
      }
    }
    return stocks;
  }

  Future<List<Candle>> load_candles() {
    // sampai 5 tahun: bisa digeser mundur, dan MA 50 sudah terisi di awal tampilan
    final from = DateTime.now().toUtc().subtract(const Duration(days: price_history_days)).toIso8601String().substring(0, 10);
    // ignore(): errornya ditampilkan FutureBuilder, yang bisa saja baru terpasang belakangan
    return Api.get('$path/prices', {'from': from})
        .then((data) => [for (final row in data['prices'] as List) Candle.from(row)])
      ..ignore();
  }

  Future<List<dynamic>> load_ranges() {
    // Satu permintaan per horizon sampai yang dipilih; tepi pita di antaranya diinterpolasi
    return Future.wait<dynamic>([
      for (final h in horizons.keys)
        if (h <= horizon) Api.get('$path/range', {'h': '$h', 'level': '$level'}),
    ])
      ..ignore();
  }

  /// Rentang hari ini (h = 1) untuk grafik 1D, dua tingkat keyakinan.
  Future<List<dynamic>> load_day_ranges() {
    return Future.wait<dynamic>([
      for (final option in [0.8, 0.95]) Api.get('$path/range', {'h': '1', 'level': '$option'}),
    ])
      ..ignore();
  }

  Future<void> choose_compare() async {
    await Api.stocks();
    if (!mounted) return;
    final picked = await pick_compare(context, widget.ticker, compared);
    if (picked != null && mounted) setState(() => compared = picked);
  }

  /// Tab rentang di chart menggeser horizon forecast; tidak memuat ulang kalau horizonnya sama.
  void use_preset(String preset) {
    final next = preset_horizons[preset];
    if (next != null && next != horizon) choose_range(new_horizon: next);
  }

  void choose_range({int? new_horizon, double? new_level}) => setState(() {
        horizon = new_horizon ?? horizon;
        level = new_level ?? level;
        ranges = load_ranges();
      });

  void open_ticket({String side = 'buy', String type = 'market', double? price, int? qty}) =>
      show_order_ticket(context, ticker: widget.ticker, side: side, type: type, price: price, qty: qty, on_done: trading.load);

  Widget _trade_buttons() => TradeButtons(
      controller: trading,
      ticker: widget.ticker,
      on_buy: open_ticket,
      on_sell: () => open_ticket(side: 'sell', qty: 1));

  /// Overlay supaya bar menempel saat halaman menggulir; ia ikut tertutup tiket dan halaman lain di atasnya.
  void _sync_bar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final phone = MediaQuery.sizeOf(context).width < 700;
      if (phone && !bar.isShowing) bar.show();
      if (!phone && bar.isShowing) bar.hide();
    });
  }

  Widget _sticky_bar(BuildContext context) {
    return Stack(children: [
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: GlassBar(child: WDiv(className: 'px-4 pb-2', child: _trade_buttons())),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 700;
    _sync_bar();
    return OverlayPortal(
      controller: bar,
      overlayChildBuilder: _sticky_bar,
      child: WDiv(className: 'flex flex-col items-stretch gap-5', children: [
        _hero(context),
        Loader<dynamic>(
            refresh: refresh,
            load: load_info,
            builder: (context, info) => _body(context, info),
            skeleton: Skeleton.block(420)),
        if (phone) WDiv(className: 'h-[72px]'),
      ]),
    );
  }

  /// Posisi dan order yang menunggu untuk saham ini; kosong kalau tidak ada.
  List<Widget> _trading_blocks() => [
        PositionCard(controller: trading, ticker: widget.ticker),
        OpenOrders(controller: trading),
      ];

  /// Lebar: grafik di kiri, panel bertab di kanan. Sempit: ditumpuk, grafik lebih dulu.
  Widget _body(BuildContext context, dynamic info) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final chart = KeyedSubtree(
        key: chart_key,
        child: compared.isEmpty
            ? _price_chart(context, wide ? 440 : 320)
            : CompareView(
                tickers: [widget.ticker, ...compared],
                height: wide ? 380 : 280,
                on_remove: (name) => setState(() => compared = [...compared]..remove(name))));
    // membandingkan: satu panel selebar halaman, tanpa panel bertab
    if (compared.isNotEmpty) {
      return WDiv(className: 'flex flex-col items-stretch gap-5', children: [..._trading_blocks(), chart]);
    }
    if (info['tier'] == 'extended') return _extended_body(context, chart, wide);
    final side = KeyedSubtree(key: side_key, child: _side(context, info, wide));
    final sentiment = _sentiment(context);
    final volatility = _volatility(context, info['volatility'] as Map<String, dynamic>?);
    final dividends = _section(context, 'Dividends and splits', 'Ex-dates and amounts per share', DividendSection(widget.ticker));
    if (!wide) {
      return WDiv(className: 'flex flex-col items-stretch gap-8', children: [
        ..._trading_blocks(),
        chart,
        side,
        sentiment,
        volatility,
        dividends,
      ]);
    }
    return LayoutBuilder(
      builder: (context, constraints) => WDiv(className: 'flex flex-row items-start gap-7', children: [
        WDiv(
          className: 'flex-1 flex flex-col items-stretch gap-8',
          children: [
            chart,
            sentiment,
            volatility,
            dividends,
          ],
        ),
        WDiv(
          className: constraints.maxWidth >= 940
              ? 'w-[360px] flex flex-col items-stretch gap-6'
              : 'w-[280px] flex flex-col items-stretch gap-6',
          children: [..._trading_blocks(), side],
        ),
      ]),
    );
  }

  /// Saham di luar 50 inti: harga, grafik, dividen, dan trading. Tanpa berita, sentimen, forecast, dan stop-loss.
  Widget _extended_body(BuildContext context, Widget chart, bool wide) {
    final dividends = _section(context, 'Dividends and splits', 'Ex-dates and amounts per share', DividendSection(widget.ticker));
    final note = WText('News, sentiment and the price forecast are only available for the 50 featured stocks.',
        className: 'text-meta text-muted');
    if (!wide) {
      return WDiv(className: 'flex flex-col items-stretch gap-8', children: [..._trading_blocks(), chart, dividends, note]);
    }
    return WDiv(className: 'flex flex-row items-start gap-7', children: [
      WDiv(className: 'flex-1 flex flex-col items-stretch gap-8', children: [chart, dividends, note]),
      WDiv(className: 'w-[320px] flex flex-col items-stretch gap-6', children: _trading_blocks()),
    ]);
  }

  Widget _price_chart(BuildContext context, double height) {
    // harga live memperbarui grafik ini sendiri; halaman tidak dimuat ulang oleh event harga
    if (intraday) {
      return IntradayChart(
        ticker: widget.ticker,
        ranges: day_ranges,
        height: height,
        poll: extended ? const Duration(seconds: 60) : null,
        on_daily: (preset) {
          setState(() {
            intraday = false;
            daily_preset = preset;
          });
          use_preset(preset);
        },
      );
    }
    return FutureBuilder<List<Candle>>(
      future: candles,
      builder: (context, prices) {
        if (prices.hasError) {
          return ErrorBox(prices.error!, on_retry: () => setState(() {
                candles = load_candles();
              }));
        }
        if (!prices.hasData) {
          return Skeleton.block(height);
        }
        return FutureBuilder<List<dynamic>>(
          future: ranges,
          builder: (context, forecast) => WDiv(className: 'flex flex-col items-stretch gap-1', children: [
            PriceChart(
              ticker: widget.ticker,
              candles: prices.data!,
              // kalau rentang gagal dimuat, grafik tetap tampil; errornya ada di tab Price range
              forecast: forecast.hasData ? build_forecast(forecast.data!, prices.data!) : null,
              height: height,
              initial_preset: daily_preset,
              on_intraday: () => setState(() => intraday = true),
              on_preset: (preset) {
                setState(() => daily_preset = preset);
                use_preset(preset);
              },
            ),
          ]),
        );
      },
    );
  }

  Widget _side(BuildContext context, dynamic info, bool wide) {
    Widget content(int index) => switch (index) {
          0 => _news(wide),
          1 => _range_tab(context),
          _ => ListenableBuilder(
              listenable: trading,
              builder: (context, _) => _StoplossPanel(widget.ticker, info['sentiment'] as Map<String, dynamic>?,
                  held: trading.held,
                  on_stop_order: (price) => open_ticket(side: 'sell', type: 'stop', price: price, qty: trading.held)),
            ),
        };
    return Material(
      type: MaterialType.transparency,
      child: WDiv(className: 'flex flex-col items-stretch gap-2', children: [
        Wrap(children: [
          for (final (index, name) in side_tabs.indexed)
            TextTab(name,
                selected: tab == index,
                on_tap: () => setState(() {
                      tab = index;
                      visited.add(index);
                    })),
        ]),
        for (var index = 0; index < side_tabs.length; index++)
          if (visited.contains(index))
            Visibility(
              key: ValueKey(index),
              visible: tab == index,
              maintainState: true,
              child: Padding(padding: const EdgeInsets.only(left: side_tab_inset), child: content(index)),
            ),
      ]),
    );
  }

  Widget _news(bool wide) {
    final list = Loader<dynamic>(
      refresh: refresh,
      skeleton: Skeleton.news(3),
      load: () => Api.get('/news/today', {'ticker': widget.ticker}),
      builder: (context, data) => NewsList(data['items'] as List),
    );
    if (!wide) return list;
    // daftar panjang digulir di dalam panel, supaya grafik di sebelahnya tidak ikut hilang
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 960),
      child: SingleChildScrollView(primary: false, padding: const EdgeInsets.only(right: 12), child: list),
    );
  }

  Widget _range_tab(BuildContext context) {
    return WDiv(className: 'flex flex-col items-start gap-4', children: [
      _choices(context, 'Time ahead', [
        for (final entry in horizons.entries)
          TextTab(entry.value, selected: horizon == entry.key, on_tap: () => choose_range(new_horizon: entry.key)),
      ]),
      _choices(context, 'Probability', [
        for (final option in [0.8, 0.95])
          TextTab('${(option * 100).round()}%', selected: level == option, on_tap: () => choose_range(new_level: option)),
      ]),
      FutureBuilder<List<dynamic>>(
        future: ranges,
        builder: (context, forecast) {
          if (forecast.hasError) return ErrorBox(forecast.error!, on_retry: choose_range);
          if (!forecast.hasData) return Skeleton.lines(4);
          return FutureBuilder<List<Candle>>(
            future: candles,
            builder: (context, prices) => Opacity(
              opacity: forecast.connectionState == ConnectionState.done ? 1 : 0.5,
              child: _range_result(context, forecast.data!.last as Map<String, dynamic>, prices.data ?? const []),
            ),
          );
        },
      ),
    ]);
  }

  /// Kelompok pilihan dengan nama, supaya tidak terbaca sebagai deretan tautan lepas.
  Widget _choices(BuildContext context, String name, List<Widget> tabs) {
    return WDiv(className: 'flex flex-col items-start', children: [
      WText(name, className: 'text-meta font-medium text-muted'),
      Wrap(children: tabs),
    ]);
  }

  Widget _range_result(BuildContext context, Map<String, dynamic> range, List<Candle> prices) {
    final text = Theme.of(context).textTheme;
    final as_of = range['as_of_day'] as String;
    final p0_day = range['p0_day'] as String?;
    bool known(Candle candle) => p0_day == null ? candle.day.compareTo(as_of) < 0 : candle.day.compareTo(p0_day) <= 0;
    // harga yang sudah lebih baru daripada titik awal rentang
    final newer = prices.where((candle) => !known(candle)).toList();
    final from_day = p0_day ?? prices.where(known).lastOrNull?.day ?? as_of;
    final days_ahead = range['h'] as int;

    return WDiv(className: 'flex flex-col items-start gap-3', children: [
      Semantics(
        liveRegion: true,
        child: Text(
            '${newer.isEmpty ? 'In ${horizons[days_ahead]}' : '${horizons[days_ahead]} after ${short_date(from_day)}'}, '
            '${widget.ticker} will likely (${((range['level'] as num) * 100).round()}%) '
            'be between ${usd(range['low'] as num)} and ${usd(range['high'] as num)}.',
            style: text.titleLarge!.copyWith(fontWeight: FontWeight.w400, height: 1.4)),
      ),
      if (newer.isNotEmpty)
        Text(
            'ⓘ A newer price exists: ${usd(newer.last.close)} on ${short_date(newer.last.day)}. '
            'This range still starts from the close of ${short_date(from_day)}, where its forecast was made.',
            style: text.bodyMedium),
      if (range['low_accuracy'] == true)
        const Text('ⓘ Less accurate beyond 1 month.'),
      Tooltip(
        message: 'Correction factor κ ${number(range['kappa'] as num)}, applied to the volatility forecast',
        child: Text(
            'Measured from ${usd(range['p0'] as num)}, the close of ${short_date(from_day)}. '
            'Volatility forecast made ${short_date(as_of)} 09:00 New York (${forecast_hour_wib(as_of)} WIB).',
            style: text.bodySmall),
      ),
      WText('The shaded band on the price chart shows this range.', className: 'text-meta text-muted'),
    ]);
  }

  /// Bagian tanpa garis pemisah; jarak sudah cukup memisahkannya.
  Widget _section(BuildContext context, String title, String subtitle, Widget child) {
    return WDiv(className: 'flex flex-col items-stretch', children: [
      Semantics(header: true, child: WText(title, className: 'text-heading font-medium text-ink')),
      WDiv(className: 'h-1'),
      WText(subtitle, className: 'text-meta text-muted'),
      WDiv(className: 'h-3.5'),
      child,
    ]);
  }

  Widget _sentiment(BuildContext context) {
    return _section(
      context,
      '30-day sentiment',
      '−1 negative to +1 positive, as of 09:00 New York. Point at or tap a day to read its news.',
      Loader<dynamic>(
        refresh: refresh,
        skeleton: Skeleton.block(180),
        load: () => Api.get('$path/sentiment', {'days': '30'}),
        builder: (context, data) {
          final series = data['series'] as List;
          return DayNewsChart(
            ticker: widget.ticker,
            days: [for (final row in series) row['day'] as String],
            plot_height: 160,
            chart: (held, on_hover, on_tap, on_exit) => Chart(
              description: 'Daily sentiment chart for ${widget.ticker}',
              height: 160,
              bar_limit: 1,
              x_labels: [for (final row in series) date_label(row['day'] as String)],
              bars: [for (final row in series) (row['s'] as num).toDouble()],
              format: score,
              held: held,
              on_hover: on_hover,
              on_tap: on_tap,
              on_exit: on_exit,
            ),
          );
        },
      ),
    );
  }

  /// Logo dan ticker tampil langsung (tujuan animasi dari daftar saham), angka menyusul.
  Widget _hero(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FutureBuilder<List<dynamic>>(
      future: load_directory(),
      builder: (context, _) {
        final stock = Api.directory[widget.ticker];
        return WDiv(className: 'flex flex-col items-start gap-3', children: [
          // HP: tombol kembali di baris sendiri di atas nama saham
          ?TitleActions.of(context)?.back,
          WDiv(className: 'flex flex-row items-center gap-3', children: [
            StockLogo(widget.ticker, size: 48),
            WDiv(
              className: 'flex-1 flex flex-col items-start',
              children: [
                Semantics(header: true, child: Text(widget.ticker, style: text.headlineSmall)),
                if (stock != null) ...[
                  WText('${stock['name']}', className: 'text-meta text-muted'),
                  WText('${stock['sector']}', className: 'text-meta text-muted'),
                ],
              ],
            ),
            WatchStar(widget.ticker, size: 26),
            ?TitleActions.of(context)?.search,
          ]),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.start, children: [
            if (MediaQuery.sizeOf(context).width >= 700) WDiv(className: 'w-[260px]', child: _trade_buttons()),
            if (!extended)
              OutlinedButton.icon(
                  onPressed: choose_compare,
                  icon: const SolarIcon('transfer-horizontal', size: 18),
                  label: Text(compared.isEmpty ? 'Compare' : 'Change comparison')),
            if (compared.isNotEmpty)
              TextButton(onPressed: () => setState(() => compared = []), child: const Text('Stop comparing')),
          ]),
          Loader<dynamic>(
              refresh: refresh, load: load_info, builder: (context, info) => _figures(context, info as Map<String, dynamic>)),
        ]);
      },
    );
  }

  Widget _figures(BuildContext context, Map<String, dynamic> info) {
    final text = Theme.of(context).textTheme;
    final price = info['price'] as Map<String, dynamic>?;
    final daily = info['sentiment'] as Map<String, dynamic>?;
    final change = price?['change'] as num?;
    Widget figure(String label, Widget value, String note) =>
        WDiv(className: 'inline-flex flex-col items-start gap-0.5', children: [
          WText(label, className: 'text-meta text-muted'),
          value,
          if (note.isNotEmpty) WText(note, className: 'text-meta text-muted'),
        ]);
    return LiveBuilder(builder: (context) {
    final live = LivePrices.quotes.value[widget.ticker];
    final live_change = live?.change;
    return Wrap(spacing: 40, runSpacing: 12, children: [
      if (live != null)
        figure(
          'Last price, ${LivePrices.note_for(live)}',
          Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(usd(live.price), style: text.headlineLarge),
            if (live_change != null) ChangeText(live_change, size: size_heading),
          ]),
          live.prev_close == null ? '' : 'vs previous close ${usd(live.prev_close!)}',
        ),
      if (price != null)
        figure(
          'Close, ${date_label(price['day'] as String)}',
          Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(usd(price['close'] as num), style: text.headlineLarge),
            if (change != null) ChangeText(change, size: size_heading),
          ]),
          '',
        ),
      QuoteFigure(widget.ticker),
      if (daily != null)
        figure(
          'Daily sentiment, 09:00 New York',
          SentimentText(daily['badge'] as String, value: daily['s'] as num?),
          '${articles(daily['n'] as num)}${daily['few_news'] == true ? ', little news' : ''}',
        ),
      if (info['tier'] != 'extended')
        Loader<dynamic>(
          refresh: refresh,
          load: () => Api.get('/stocks/live-sentiment'),
          builder: (context, data) {
            final live = (data['items'] as List).where((item) => item['ticker'] == widget.ticker).firstOrNull;
            if (live == null || live['n_live'] == 0) {
              return figure('Last 8 hours', WText('No news', className: 'text-meta font-medium text-ink'), '');
            }
            return figure('Last 8 hours', SentimentText(live['badge'] as String, value: live['s_live'] as num),
                articles(live['n_live'] as num));
          },
        ),
    ]);
    });
  }

  Widget _volatility(BuildContext context, Map<String, dynamic>? meter) {
    const levels = {'low': 'Low', 'medium': 'Medium', 'high': 'High'};
    return _section(
      context,
      'Volatility',
      'Today’s estimate',
      meter == null
          ? const Text('The forecast is not available yet.')
          : WDiv(className: 'flex flex-col items-start gap-3', children: [
              Metric('Estimated daily volatility', percent(meter['sigma_1'] as num, 2)),
              if (meter['level'] != null)
                WText('${levels[meter['level']]} compared with ${widget.ticker}’s past year',
                    className: 'text-body font-medium text-ink'),
              Loader<dynamic>(
                refresh: refresh,
                skeleton: Skeleton.block(150),
                load: () => Api.get('$path/volatility'),
                builder: (context, data) {
                  final series = data['series'] as List;
                  return Chart(
                    description: 'Historical daily volatility chart for ${widget.ticker}',
                    height: 130,
                    x_labels: [for (final row in series) date_label(row['day'] as String)],
                    series: [
                      Series('Daily volatility', [for (final row in series) (row['sigma'] as num).toDouble()], primary_strong,
                          width: 1.2),
                    ],
                    format: percent,
                  );
                },
              ),
            ]),
    );
  }
}

class _StoplossPanel extends StatefulWidget {
  const _StoplossPanel(this.ticker, this.sentiment, {this.on_stop_order, this.held = 0});

  final String ticker;
  final Map<String, dynamic>? sentiment;
  final int held;

  /// Membuka tiket jual stop dengan harga stop ini dan seluruh posisi.
  final void Function(double price)? on_stop_order;

  @override
  State<_StoplossPanel> createState() => _StoplossPanelState();
}

class _StoplossPanelState extends State<_StoplossPanel> {
  final price = TextEditingController();
  Map<String, dynamic>? result;
  Object? error;
  var busy = false;

  @override
  void initState() {
    super.initState();
    calculate();
  }

  @override
  void dispose() {
    price.dispose();
    super.dispose();
  }

  Future<void> calculate() async {
    final entry = parse_amount(price.text);
    if (price.text.trim().isNotEmpty && (entry == null || entry >= 10000000)) {
      setState(() => error = 'The entry price must be a number between 0 and 10 million.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await Api.post('/stoploss', {'ticker': widget.ticker, 'entry_price': ?entry});
      if (mounted) setState(() => result = response as Map<String, dynamic>);
    } catch (e) {
      if (mounted) {
        setState(() {
          result = null;
          error = e;
        });
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final sentiment = widget.sentiment;
    return WDiv(className: 'flex flex-col items-start gap-3', children: [
        WText('Distance follows the 1-week volatility estimate', className: 'text-meta text-muted'),
        Field(
          'Entry price (USD)',
          child: TextField(
            controller: price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'Empty = latest close'),
            onSubmitted: (_) => calculate(),
          ),
        ),
        FilledButton(onPressed: busy ? null : calculate, child: Text(busy ? 'Calculating…' : 'Calculate stop-loss')),
        if (error != null) ErrorBox(error!),
        if (result != null) ...[
          WText(
              price.text.trim().isNotEmpty
                  ? 'Entry price ${usd(result!['entry_price'] as num)}'
                  : result!['p0_day'] == null
                      ? 'Entry price ${usd(result!['entry_price'] as num)}: the close before the latest forecast.'
                      : 'Entry price ${usd(result!['entry_price'] as num)}: the close of '
                          '${short_date(result!['p0_day'] as String)}.',
              className: 'text-meta text-muted'),
          for (final profile in result!['profiles'] as List)
            WDiv(
              className: 'py-2 flex flex-row items-center gap-3',
              children: [
                WDiv(
                  className: 'flex-1 flex flex-col items-start',
                  children: [
                    WText(profile_labels[profile['profile']] ?? profile['profile'] as String,
                        className: 'text-body font-medium text-ink'),
                    if (profile['hit_prob_1m'] != null)
                      WText('Chance of being hit within 1 month: ${percent(profile['hit_prob_1m'] as num, 0)}',
                          className: 'text-meta text-muted'),
                    if (widget.on_stop_order != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                            onPressed: widget.held == 0
                                ? null
                                : () => widget.on_stop_order!((profile['stop_price'] as num).toDouble()),
                            child: const Text('Set as stop order')),
                      ),
                  ],
                ),
                WDiv(className: 'flex flex-col items-end', children: [
                  Text(usd(profile['stop_price'] as num),
                      style: Theme.of(context).textTheme.titleLarge!.copyWith(fontFeatures: tabular, fontWeight: FontWeight.w400)),

                  // jarak dibatasi 3% sampai 25% (core/stoploss.py); tanpa penjelasan dua profil tampak kembar
                  WText(
                      '−${percent(profile['distance'] as num)}'
                      '${(profile['distance'] as num) >= 0.25 ? ' (maximum)' : (profile['distance'] as num) <= 0.03 ? ' (minimum)' : ''}',
                      className: 'text-meta text-muted'),
                ]),
              ],
            ),
        ],
        if (result != null && widget.on_stop_order != null && widget.held == 0)
          WText('Buy ${widget.ticker} first to set a stop.', className: 'text-meta text-muted'),
        if (sentiment != null)
          WText(
              '${widget.ticker} sentiment today: ${sentiment_labels[sentiment['badge']]!.toLowerCase()} '
              '(${articles(sentiment['n'] as num)}).',
              className: 'text-meta text-muted'),
    ]);
  }
}
