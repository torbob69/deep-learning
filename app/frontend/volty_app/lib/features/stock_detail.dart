import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';

const horizons = {1: '1 day', 5: '1 week', 10: '2 weeks', 21: '1 month', 63: '3 months'};
const profile_labels = {'conservative': 'Conservative', 'moderate': 'Moderate', 'aggressive': 'Aggressive'};
// panjang riwayat di grafik mengikuti horizon, supaya pita forecast tidak jadi irisan tipis
const history_days = {1: 30, 5: 30, 10: 45, 21: 60, 63: 90};

class StockDetailPage extends StatefulWidget {
  const StockDetailPage(this.ticker, {super.key});

  final String ticker;

  @override
  State<StockDetailPage> createState() => _StockDetailPageState();
}

class _StockDetailPageState extends State<StockDetailPage> {
  StreamSubscription<dynamic>? subscription;
  var refresh = 0;

  String get path => '/stocks/${Uri.encodeComponent(widget.ticker)}';

  @override
  void initState() {
    super.initState();
    subscription = Api.events(['news', 'forecast']).listen((_) => setState(() => refresh++));
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<dynamic> load_info() async {
    await Api.stocks();
    return Api.get(path);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
      _hero(context),
      Loader<dynamic>(
        refresh: refresh,
        load: load_info,
        builder: (context, info) => Columns(left_flex: 3, right_flex: 2, left: [
          _RangePanel(path, widget.ticker, refresh),
          Panel(
            title: '${widget.ticker} news',
            child: Loader<dynamic>(
              refresh: refresh,
              load: () => Api.get('/news/today', {'ticker': widget.ticker}),
              builder: (context, data) => NewsList(data['items'] as List),
            ),
          ),
        ], right: [
          _StoplossPanel(widget.ticker, info['sentiment'] as Map<String, dynamic>?),
          _volatility(context, info['volatility'] as Map<String, dynamic>?),
          Panel(
            title: '30-day sentiment',
            subtitle: '−1 negative to +1 positive, as of 09:00 New York',
            child: Loader<dynamic>(
              refresh: refresh,
              load: () => Api.get('$path/sentiment', {'days': '30'}),
              builder: (context, data) {
                final series = data['series'] as List;
                return Chart(
                  description: 'Daily sentiment chart for ${widget.ticker}',
                  height: 160,
                  bar_limit: 1,
                  x_labels: [for (final row in series) date_label(row['day'] as String)],
                  bars: [for (final row in series) (row['s'] as num).toDouble()],
                  format: score,
                );
              },
            ),
          ),
        ]),
      ),
    ]);
  }

  /// Logo dan ticker tampil langsung (tujuan animasi dari daftar saham), angka menyusul.
  Widget _hero(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FutureBuilder<List<dynamic>>(
      future: Api.stocks(),
      builder: (context, _) {
        final stock = Api.directory[widget.ticker];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Row(spacing: 12, children: [
            Hero(tag: 'logo-${widget.ticker}', child: StockLogo(widget.ticker, size: 48)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(widget.ticker, style: text.headlineSmall)),
                if (stock != null) Text('${stock['name']} · ${stock['sector']}', style: text.bodySmall),
              ]),
            ),
            WatchStar(widget.ticker, size: 26),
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
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 2, children: [
          Text(label, style: text.bodySmall),
          value,
          if (note.isNotEmpty) Text(note, style: text.bodySmall),
        ]);
    return Wrap(spacing: 40, runSpacing: 12, children: [
      if (price != null)
        figure(
          'Close, ${date_label(price['day'] as String)}',
          Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(usd(price['close'] as num), style: text.headlineLarge),
            if (change != null) ChangeText(change, size: size_heading),
          ]),
          '',
        ),
      if (daily != null)
        figure(
          'Daily sentiment, 09:00 New York',
          SentimentText(daily['badge'] as String, value: daily['s'] as num?),
          '${articles(daily['n'] as num)}${daily['few_news'] == true ? ' · little news' : ''}',
        ),
      Loader<dynamic>(
        refresh: refresh,
        load: () => Api.get('/stocks/live-sentiment'),
        builder: (context, data) {
          final live = (data['items'] as List).where((item) => item['ticker'] == widget.ticker).firstOrNull;
          if (live == null || live['n_live'] == 0) {
            return figure('Last 8 hours', Text('No news', style: text.labelMedium), '');
          }
          return figure('Last 8 hours', SentimentText(live['badge'] as String, value: live['s_live'] as num),
              articles(live['n_live'] as num));
        },
      ),
    ]);
  }

  Widget _volatility(BuildContext context, Map<String, dynamic>? meter) {
    final text = Theme.of(context).textTheme;
    const levels = {'low': 'Low', 'medium': 'Medium', 'high': 'High'};
    return Panel(
      title: 'Volatility',
      subtitle: 'Today’s estimate',
      child: meter == null
          ? const Text('The forecast is not available yet.')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
              Metric('Estimated daily volatility', percent(meter['sigma_1'] as num, 2)),
              if (meter['level'] != null)
                Text('${levels[meter['level']]} compared with ${widget.ticker}’s past year', style: text.titleMedium),
              Loader<dynamic>(
                refresh: refresh,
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

class _RangePanel extends StatefulWidget {
  const _RangePanel(this.path, this.ticker, this.refresh);

  final String path;
  final String ticker;
  final int refresh;

  @override
  State<_RangePanel> createState() => _RangePanelState();
}

class _RangePanelState extends State<_RangePanel> {
  var horizon = 5;
  var level = 0.8;

  Future<(List<dynamic>, List<dynamic>)> load() async {
    // Satu permintaan per horizon sampai yang dipilih; tepi pita di antaranya diinterpolasi
    final ranges = await Future.wait([
      for (final h in horizons.keys)
        if (h <= horizon) Api.get('${widget.path}/range', {'h': '$h', 'level': '$level'}),
    ]);
    final from = DateTime.now().toUtc().subtract(const Duration(days: 150));
    final prices = await Api.get('${widget.path}/prices', {'from': from.toIso8601String().substring(0, 10)});
    return (ranges, prices['prices'] as List);
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Price range',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Wrap(spacing: 32, runSpacing: 8, children: [
          _choices(context, 'Time ahead', [
            for (final entry in horizons.entries)
              TextTab(entry.value, selected: horizon == entry.key, on_tap: () => setState(() => horizon = entry.key)),
          ]),
          _choices(context, 'Probability', [
            for (final option in [0.8, 0.95])
              TextTab('${(option * 100).round()}%', selected: level == option, on_tap: () => setState(() => level = option)),
          ]),
        ]),
        Loader<(List<dynamic>, List<dynamic>)>(
          key: ValueKey('$horizon-$level'),
          refresh: widget.refresh,
          load: load,
          builder: (context, data) => _result(context, data.$1, data.$2),
        ),
      ]),
    );
  }

  /// Kelompok pilihan dengan nama, supaya tidak terbaca sebagai deretan tautan lepas.
  Widget _choices(BuildContext context, String name, List<Widget> tabs) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(name, style: Theme.of(context).textTheme.labelSmall),
      Wrap(children: tabs),
    ]);
  }

  Widget _result(BuildContext context, List<dynamic> ranges, List<dynamic> prices) {
    final text = Theme.of(context).textTheme;
    final range = ranges.last as Map<String, dynamic>;
    final as_of = range['as_of_day'] as String;
    final p0 = (range['p0'] as num).toDouble();

    // pita berangkat dari close sebelum hari forecast (p0_day); server lama tidak mengirim tanggalnya
    final p0_day = range['p0_day'] as String?;
    bool known(dynamic row) =>
        p0_day == null ? (row['day'] as String).compareTo(as_of) < 0 : (row['day'] as String).compareTo(p0_day) <= 0;
    var before = prices.where(known).toList();
    final keep = history_days[range['h']]!;
    if (before.length > keep) before = before.sublist(before.length - keep);
    final after = prices.where((row) => !known(row)).take(range['h'] as int).toList();
    final start = before.length - 1;
    // harga yang sudah lebih baru daripada titik awal rentang
    final newer = prices.where((row) => !known(row)).toList();
    final from_day = p0_day ?? (before.isEmpty ? as_of : before.last['day'] as String);
    final days_ahead = range['h'] as int;
    final length = before.length + days_ahead;

    final low = List<double?>.filled(length, null);
    final high = List<double?>.filled(length, null);
    if (start >= 0) {
      var previous_h = 0;
      var previous_low = p0, previous_high = p0;
      low[start] = high[start] = p0;
      for (final row in ranges) {
        final h = row['h'] as int;
        final next_low = (row['low'] as num).toDouble(), next_high = (row['high'] as num).toDouble();
        for (var day = previous_h + 1; day <= h; day++) {
          final ratio = (day - previous_h) / (h - previous_h);
          low[start + day] = previous_low + (next_low - previous_low) * ratio;
          high[start + day] = previous_high + (next_high - previous_high) * ratio;
        }
        previous_h = h;
        previous_low = next_low;
        previous_high = next_high;
      }
    }
    final closes = [for (final row in [...before, ...after]) (row['close'] as num).toDouble()];
    final labels = [
      for (final row in [...before, ...after]) short_date(row['day'] as String),
      for (var i = after.length; i < days_ahead; i++) 'Trading day ${i + 1}',
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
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
            'ⓘ A newer price exists: ${usd(newer.last['close'] as num)} on ${short_date(newer.last['day'] as String)}. '
            'This range still starts from the close of ${short_date(from_day)}, where its forecast was made.',
            style: text.bodyMedium),
      if (range['low_accuracy'] == true)
        const Text('ⓘ Ranges of 1 month and longer are less accurate than short horizons.'),
      Chart(
        description: '${widget.ticker} price chart with the forward range',
        x_labels: labels,
        bands: [Band('Range', low, high, primary_strong.withValues(alpha: 0.28))],
        series: [Series('Close', closes, primary_strong)],
        format: usd,
      ),
      Tooltip(
        message: 'Correction factor κ ${number(range['kappa'] as num)}, applied to the volatility forecast',
        child: Text(
            'Measured from ${usd(p0)}, the close of ${short_date(from_day)}. '
            'Volatility forecast made ${short_date(as_of)} 09:00 New York (${forecast_hour_wib(as_of)} WIB).',
            style: text.bodySmall),
      ),
    ]);
  }
}

class _StoplossPanel extends StatefulWidget {
  const _StoplossPanel(this.ticker, this.sentiment);

  final String ticker;
  final Map<String, dynamic>? sentiment;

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
    final text = Theme.of(context).textTheme;
    final sentiment = widget.sentiment;
    return Panel(
      title: 'Stop-loss',
      subtitle: 'Distance follows the 1-week volatility estimate',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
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
          Text(
              price.text.trim().isNotEmpty
                  ? 'Entry price ${usd(result!['entry_price'] as num)}'
                  : result!['p0_day'] == null
                      ? 'Entry price ${usd(result!['entry_price'] as num)}: the close before the latest forecast.'
                      : 'Entry price ${usd(result!['entry_price'] as num)}: the close of '
                          '${short_date(result!['p0_day'] as String)}.',
              style: text.bodySmall),
          for (final profile in result!['profiles'] as List)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
              child: Row(spacing: 12, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(profile_labels[profile['profile']] ?? profile['profile'] as String, style: text.titleMedium),
                    if (profile['hit_prob_1m'] != null)
                      Text('Chance of being hit within 1 month: ${percent(profile['hit_prob_1m'] as num, 0)}',
                          style: text.bodySmall),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(usd(profile['stop_price'] as num),
                      style: text.titleLarge!.copyWith(fontFeatures: tabular, fontWeight: FontWeight.w400)),
                  // jarak dibatasi 3% sampai 25% (core/stoploss.py); tanpa penjelasan dua profil tampak kembar
                  Text(
                      '−${percent(profile['distance'] as num)}'
                      '${(profile['distance'] as num) >= 0.25 ? ' (maximum)' : (profile['distance'] as num) <= 0.03 ? ' (minimum)' : ''}',
                      style: text.bodySmall),
                ]),
              ]),
            ),
        ],
        if (sentiment != null)
          Text(
              '${widget.ticker} sentiment today: ${sentiment_labels[sentiment['badge']]!.toLowerCase()} '
              '(${articles(sentiment['n'] as num)}).',
              style: text.bodySmall),
      ]),
    );
  }
}
