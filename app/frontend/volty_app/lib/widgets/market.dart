import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'common.dart';
import 'logo.dart';
import 'motion.dart';
import 'skeleton.dart';
import 'solar_icon.dart';

class Quote {
  Quote(
    this.ticker,
    this.closes, [
    this.days = const [],
    this.live_prices = false,
  ]);

  final String ticker;
  final List<double> closes;
  final List<String> days;

  /// Harga dan perubahan memakai harga live (IEX) kalau ada. Dimatikan untuk layar 3D simulator,
  /// yang harus tetap memakai close harian.
  final bool live_prices;

  LiveQuote? get live => live_prices ? LivePrices.quotes.value[ticker] : null;
  double get close => live?.price ?? closes.last;
  double get change =>
      live?.change ?? closes.last / closes[closes.length - 2] - 1;

  Quote with_live() => Quote(ticker, closes, days, true);
}

/// Seperti load_quotes, tetapi harga dan perubahan mengikuti harga live. Sparkline tetap harian.
Future<List<Quote>> load_live_quotes() async {
  final quotes = await load_quotes();
  return [for (final quote in quotes) quote.with_live()];
}

/// Watchlist: saham inti dengan harga live, ditambah saham lain yang diberi bintang dengan close harian terakhirnya.
Future<List<Quote>> load_watchlist_quotes() async {
  final quotes = await load_live_quotes();
  final known = {for (final quote in quotes) quote.ticker};
  final extra = [for (final ticker in Api.watchlist.value) if (!known.contains(ticker)) ticker];
  if (extra.isEmpty) return quotes;
  try {
    final data = await Api.get('/stocks/browse', {'tickers': extra.join(','), 'page_size': '50'}) as Map<String, dynamic>;
    for (final item in data['items'] as List) {
      final stock = item as Map<String, dynamic>;
      Api.remember(stock);
      final close = (stock['close'] as num?)?.toDouble(), change = (stock['change'] as num?)?.toDouble();
      if (close == null || change == null) continue;
      final day = stock['day'] as String;
      quotes.add(Quote(stock['ticker'] as String, [close / (1 + change), close], [day, day]).with_live());
    }
  } catch (_) {
    // saham tambahan hanya pelengkap; daftar inti tetap tampil
  }
  return quotes;
}

/// Harga semua saham; saham yang gagal dimuat dilewati.
Future<List<Quote>> load_quotes() async {
  final stocks = await Api.stocks();
  final quotes = await Future.wait([
    for (final stock in stocks)
      Api.month_prices(stock['ticker'] as String)
          .then<Quote?>((rows) {
            final closes = [
              for (final row in rows) (row['close'] as num).toDouble(),
            ];
            final days = [for (final row in rows) row['day'] as String];
            return closes.length < 2
                ? null
                : Quote(stock['ticker'] as String, closes, days);
          })
          .catchError((Object _) => null),
  ]);
  final loaded = quotes.nonNulls.toList();
  if (loaded.isEmpty) throw ApiError('Prices could not be loaded.');
  return loaded;
}

/// (ticker, σ̂ harian, level) diurutkan dari yang paling volatil.
Future<List<(String, double, String?)>> load_volatility() async {
  final stocks = await Api.stocks();
  final rows = await Future.wait([
    for (final stock in stocks)
      Api.detail(stock['ticker'] as String)
          .then<(String, double, String?)?>((info) {
            final meter = info['volatility'] as Map<String, dynamic>?;
            if (meter == null) return null;
            return (
              stock['ticker'] as String,
              (meter['sigma_1'] as num).toDouble(),
              meter['level'] as String?,
            );
          })
          .catchError((Object _) => null),
  ]);
  return rows.nonNulls.toList()..sort((a, b) => b.$2.compareTo(a.$2));
}

class Sparkline extends StatelessWidget {
  const Sparkline(this.values, this.color, {super.key, this.height = 36});

  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(double.infinity, height),
      painter: _SparkPainter(values, color),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(min), high = values.reduce(max);
    final span = high == low ? 1 : high - low;
    final line = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 2 - (values[i] - low) / span * (size.height - 4);
      i == 0 ? line.moveTo(x, y) : line.lineTo(x, y);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.values != values || old.color != color;
}

class WatchStar extends StatelessWidget {
  const WatchStar(this.ticker, {super.key, this.size = 22});

  final String ticker;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: Api.watchlist,
      builder: (context, list, _) {
        final watched = list.contains(ticker);
        return IconButton(
          tooltip: watched
              ? 'Remove $ticker from watchlist'
              : 'Add $ticker to watchlist',
          // bintang membesar sebentar sebagai tanda tersimpan
          icon: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutQuart,
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: Tween(begin: 0.6, end: 1.0).animate(animation),
              child: child,
            ),
            child: SolarIcon(
              watched ? 'star-solid' : 'star',
              key: ValueKey(watched),
              size: size,
              color: watched ? star_color : muted,
            ),
          ),
          onPressed: () => Api.toggle_watch(ticker),
        );
      },
    );
  }
}

/// Baris ringkas: peringkat opsional, logo, ticker, lalu angka di kanan.
class CompactStock extends StatelessWidget {
  const CompactStock(
    this.ticker, {
    super.key,
    required this.value,
    required this.note,
    this.rank,
    this.note_color,
  });

  final String ticker;
  final Widget value;
  final String note;
  final int? rank;
  final Color? note_color;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: WDiv(
        className: 'flex flex-row items-center gap-[10px] px-1 py-[6px]',
        children: [
          if (rank != null)
            WDiv(
              className: 'w-[26px]',
              child: Text(
                '$rank',
                maxLines: 1,
                softWrap: false,
                style: display_style(size_meta, color: muted),
              ),
            ),
          StockLogo(ticker, size: 30),
          WDiv(
            className: 'flex-1 flex flex-col items-start',
            children: [
              WText(ticker, className: 'text-body font-medium text-ink'),
              WText(
                Api.directory[ticker]?['name'] as String? ?? '',
                className: 'text-meta text-muted truncate',
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 104),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: WDiv(
                className: 'flex flex-col items-end',
                children: [
                  value,
                  WText(
                    note,
                    className: 'text-meta text-muted',
                    foregroundColor: note_color,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Peta sektor: luas petak mengikuti kekuatan skor, warna mengikuti arahnya, disusun seperti puzzle.
class SectorHeatmap extends StatelessWidget {
  const SectorHeatmap(
    this.sectors, {
    super.key,
    required this.on_select,
    this.selected,
    this.row_height = 68,
    this.compact = false,
  });

  final List<dynamic> sectors;
  final ValueChanged<String> on_select;
  final String? selected;
  final double row_height;

  /// Petak ringkas (nama dan skor) untuk dipakai sebagai filter di atas berita.
  final bool compact;

  // ditambah dasar supaya sektor berskor nol tetap terbaca dan bisa diklik
  static double _weight(dynamic item) =>
      0.25 + ((item['s'] as num?)?.abs() ?? 0);

  /// Treemap: daftar dibelah dua yang bobotnya hampir sama, lalu kotaknya dibelah mengikuti perbandingan itu.
  static List<(dynamic, Rect)> _split(List<dynamic> items, Rect rect) {
    if (items.length == 1) return [(items.first, rect)];
    final total = items.fold(0.0, (sum, item) => sum + _weight(item));
    var cut = 1;
    var first = _weight(items.first);
    while (cut < items.length - 1 &&
        (first + _weight(items[cut]) - total / 2).abs() <
            (first - total / 2).abs()) {
      first += _weight(items[cut]);
      cut++;
    }
    // dibelah ke samping selagi kotaknya cukup lebar, supaya petak tidak jadi pilar tipis yang teksnya mengecil
    final sideways = rect.width >= rect.height * 2.2;
    final at = sideways
        ? rect.left + rect.width * first / total
        : rect.top + rect.height * first / total;
    return [
      ..._split(
        items.sublist(0, cut),
        sideways
            ? Rect.fromLTRB(rect.left, rect.top, at, rect.bottom)
            : Rect.fromLTRB(rect.left, rect.top, rect.right, at),
      ),
      ..._split(
        items.sublist(cut),
        sideways
            ? Rect.fromLTRB(at, rect.top, rect.right, rect.bottom)
            : Rect.fromLTRB(rect.left, at, rect.right, rect.bottom),
      ),
    ];
  }

  double height_for(double width) {
    if (compact) return width >= 480 ? 200 : 250;
    return row_height * (width >= 420 ? 4 : 6);
  }

  @override
  Widget build(BuildContext context) {
    if (sectors.isEmpty) return const SizedBox.shrink();
    final sorted = [...sectors]
      ..sort((a, b) => _weight(b).compareTo(_weight(a)));
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth,
          height_for(constraints.maxWidth),
        );
        // satu blok utuh dipisah garis 1px, bukan petak-petak lepas
        final heatmap = ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                for (final (item, rect) in _split(sorted, Offset.zero & size))
                  Positioned(
                    left: rect.left,
                    top: rect.top,
                    // sisi dalam dikurangi 1 untuk garis pemisah
                    width: rect.width - (rect.right < size.width - 0.5 ? 1 : 0),
                    height:
                        rect.height - (rect.bottom < size.height - 0.5 ? 1 : 0),
                    child: _tile(
                      context,
                      item,
                      stacked: compact && rect.width < 170,
                    ),
                  ),
              ],
            ),
          ),
        );
        // fokus menggelapkan petak; sorotan terang bawaan menurunkan kontras teksnya
        return Theme(
          data: Theme.of(context).copyWith(focusColor: Colors.black26),
          child: heatmap,
        );
      },
    );
  }

  Widget _tile(BuildContext context, dynamic item, {bool stacked = false}) {
    final name = item['sector'] as String;
    final s = item['s'] as num?;
    final arrow = s == null
        ? ''
        : (s >= 0.15 ? '↑ ' : (s <= -0.15 ? '↓ ' : '→ '));
    final is_selected = selected == name;
    final fill = is_selected
        ? primary
        : (s == null ? surface : (s >= 0 ? heat_gain : heat_loss));
    // centang: tanda pilihan yang tidak bergantung warna
    final title = WDiv(
      className: 'flex flex-row items-center gap-1',
      children: [
        if (is_selected) const SolarIcon('check-circle', size: 14, color: ink),
        WText(short_sector(name), className: 'text-meta font-medium text-ink'),
      ],
    );
    return Tooltip(
      message:
          '$name: ${s == null ? 'no news' : '${score(s)}, ${articles(item['n'] as num)}'}',
      child: Tappable(
        on_tap: () => on_select(name),
        selected: is_selected,
        color: fill,
        hover: Colors.black26,
        corner: 0,
        child: _Shine(
          active: fill == heat_gain,
          child: WDiv(
            className: compact ? 'px-[10px] py-1' : 'px-[10px] py-[6px]',
            child: compact
                // diperkecil kalau petaknya sempit (HP), tidak pernah terpotong
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    // petak sempit: nama di atas skor
                    child: WDiv(
                      className: stacked
                          ? 'flex flex-col'
                          : 'flex flex-row items-center gap-2',
                      children: [
                        title,
                        Text(
                          s == null ? '–' : '$arrow${score(s)}',
                          style: display_style(size_meta),
                        ),
                      ],
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: WDiv(
                      className: 'flex flex-col items-start',
                      children: [
                        title,
                        Text(
                          s == null ? '–' : '$arrow${score(s)}',
                          style: display_style(size_heading),
                        ),
                        WText(
                          '${item['n']} news',
                          className: 'text-meta text-ink',
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Kilau yang menyapu petak hijau sesekali. Diam saat gerak dikurangi atau dijeda lewat pita harga.
class _Shine extends StatefulWidget {
  const _Shine({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_Shine> createState() => _ShineState();
}

class _ShineState extends State<_Shine> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void initState() {
    super.initState();
    motion_paused.addListener(sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_Shine old) {
    super.didUpdateWidget(old);
    sync();
  }

  bool get moving =>
      widget.active &&
      !motion_paused.value &&
      !MediaQuery.disableAnimationsOf(context);

  void sync() {
    if (!moving) {
      controller.reset();
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    motion_paused.removeListener(sync);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) {
      // menyapu pada sepertiga awal putaran, sisanya diam
      final x =
          -2.5 +
          5 * Curves.easeInOut.transform((controller.value * 3).clamp(0, 1));
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: widget.active && controller.value > 0
              ? LinearGradient(
                  begin: Alignment(x - 0.7, -0.6),
                  end: Alignment(x + 0.7, 0.6),
                  colors: [
                    Colors.white.withValues(alpha: 0),
                    Colors.white.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0),
                  ],
                )
              : null,
        ),
        child: child,
      );
    },
  );
}

const ticker_height = 46.0;

/// Pita harga berjalan. Berhenti saat disorot dan bisa dijeda.
class TickerTape extends StatefulWidget {
  const TickerTape({super.key});

  @override
  State<TickerTape> createState() => _TickerTapeState();
}

class _TickerTapeState extends State<TickerTape>
    with SingleTickerProviderStateMixin {
  // posisi dan status jeda dipertahankan saat pindah halaman
  static var offset = 0.0;
  // tiap halaman membuat pita baru; data terakhir dipakai supaya tidak berkedip "Loading"
  static List<Quote>? latest;

  late final scroll = ScrollController(initialScrollOffset: offset);
  late final Ticker ticker = createTicker(step);
  var last = Duration.zero;
  var hovered = false;
  late final quotes = load_live_quotes().then((value) => latest = value);

  @override
  void initState() {
    super.initState();
    LivePrices.start();
    ticker.start();
  }

  void step(Duration elapsed) {
    final seconds = (elapsed - last).inMicroseconds / 1e6;
    last = elapsed;
    // selalu berjalan kecuali dijeda sendiri (diminta user; tombol jeda memenuhi kebutuhan aksesibilitas)
    if (motion_paused.value || hovered || !scroll.hasClients) return;
    offset = scroll.offset + 40 * seconds;
    scroll.jumpTo(offset);
  }

  @override
  void dispose() {
    LivePrices.stop();
    ticker.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: ticker_height,
          // kaca: tembus pandang, tepi bawah menangkap cahaya
          decoration: BoxDecoration(
            color: surface.withValues(alpha: 0.5),
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          // InkWell butuh Material sendiri karena latarnya bukan Material
          child: Material(
            type: MaterialType.transparency,
            child: FutureBuilder<List<Quote>>(
              future: quotes,
              initialData: latest,
              builder: (context, snapshot) {
                final data = snapshot.data;
                if (data == null) {
                  if (snapshot.hasError) {
                    return const Center(
                      child: WText(
                        'Prices could not be loaded',
                        className: 'text-meta text-white',
                      ),
                    );
                  }
                  return WDiv(
                    className: 'px-4 py-[13px]',
                    child: Skeleton.block(18),
                  );
                }
                return WDiv(
                  className: 'flex flex-row items-center',
                  children: [
                    IconButton(
                      tooltip: motion_paused.value
                          ? 'Play ticker'
                          : 'Pause ticker',
                      color: Colors.white,
                      icon: SolarIcon(
                        motion_paused.value ? 'play' : 'pause',
                        size: 18,
                      ),
                      onPressed: () => setState(
                        () => motion_paused.value = !motion_paused.value,
                      ),
                    ),
                    Expanded(
                      child: MouseRegion(
                        onEnter: (_) => hovered = true,
                        onExit: (_) => hovered = false,
                        child: ScrollConfiguration(
                          // bisa diseret dengan mouse, bukan hanya sentuhan
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: PointerDeviceKind.values.toSet(),
                            scrollbars: false,
                          ),
                          child: ValueListenableBuilder<Map<String, LiveQuote>>(
                            valueListenable: LivePrices.quotes,
                            builder: (context, _, _) => ListView.builder(
                              controller: scroll,
                              scrollDirection: Axis.horizontal,
                              itemBuilder: (context, index) =>
                                  _item(context, data[index % data.length]),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 700)
                      ValueListenableBuilder<Map<String, LiveQuote>>(
                        valueListenable: LivePrices.quotes,
                        builder: (context, _, _) => WDiv(
                          className: 'px-3',
                          child: WText(
                            LivePrices.note(),
                            className: 'text-meta text-white/70',
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, Quote quote) {
    final up = quote.change >= 0;
    return InkWell(
      onTap: () => Navigator.pushNamed(context, '/stocks/${quote.ticker}'),
      child: WDiv(
        className: 'flex flex-row items-center gap-2 px-[14px]',
        children: [
          StockLogo(quote.ticker, size: 24),
          Text(
            quote.ticker,
            style: display_style(size_meta, color: Colors.white),
          ),
          Text(
            usd(quote.close),
            style: display_style(
              size_meta,
              weight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
          Text(
            '${up ? '↑' : '↓'} ${percent(quote.change.abs(), 2)}',
            style: display_style(size_meta, color: up ? gain_text : loss_text),
          ),
        ],
      ),
    );
  }
}

/// Daftar peringkat di dalam panel.
class RankPanel extends StatelessWidget {
  const RankPanel({
    super.key,
    required this.title,
    required this.rows,
    this.subtitle,
    this.more,
  });

  final String title;
  final String? subtitle;
  final List<Widget> rows;
  final String? more;

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: title,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...rows,
          if (more != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.pushNamed(context, more!),
                child: const Text('See all'),
              ),
            ),
        ],
      ),
    );
  }
}
