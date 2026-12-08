import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import 'common.dart';
import 'logo.dart';
import 'motion.dart';

class Quote {
  Quote(this.ticker, this.closes, [this.days = const []]);

  final String ticker;
  final List<double> closes;
  final List<String> days;

  double get close => closes.last;
  double get change => closes.last / closes[closes.length - 2] - 1;
}

/// Harga semua saham; saham yang gagal dimuat dilewati.
Future<List<Quote>> load_quotes() async {
  final stocks = await Api.stocks();
  final quotes = await Future.wait([
    for (final stock in stocks)
      Api.month_prices(stock['ticker'] as String)
          .then<Quote?>((rows) {
            final closes = [for (final row in rows) (row['close'] as num).toDouble()];
            final days = [for (final row in rows) row['day'] as String];
            return closes.length < 2 ? null : Quote(stock['ticker'] as String, closes, days);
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
            return (stock['ticker'] as String, (meter['sigma_1'] as num).toDouble(), meter['level'] as String?);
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
    child: CustomPaint(size: Size(double.infinity, height), painter: _SparkPainter(values, color)),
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
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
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
          tooltip: watched ? 'Remove $ticker from watchlist' : 'Add $ticker to watchlist',
          // bintang membesar sebentar sebagai tanda tersimpan
          icon: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutQuart,
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(animation), child: child),
            child: Icon(watched ? Icons.star : Icons.star_border,
                key: ValueKey(watched), size: size, color: watched ? primary_strong : muted),
          ),
          onPressed: () => Api.toggle_watch(ticker),
        );
      },
    );
  }
}

/// Baris ringkas: peringkat opsional, logo, ticker, lalu angka di kanan.
class CompactStock extends StatelessWidget {
  const CompactStock(this.ticker, {super.key, required this.value, required this.note, this.rank, this.note_color});

  final String ticker;
  final Widget value;
  final String note;
  final int? rank;
  final Color? note_color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          spacing: 10,
          children: [
            if (rank != null)
              SizedBox(
                width: 26,
                child: Text('$rank', maxLines: 1, softWrap: false, style: display_style(size_meta, color: muted)),
              ),
            StockLogo(ticker, size: 30),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ticker, style: text.titleMedium),
                  Text(
                    Api.directory[ticker]?['name'] as String? ?? '',
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    value,
                    Text(note, style: text.bodySmall!.copyWith(color: note_color)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Peta sektor: lebar petak mengikuti jumlah berita, warna mengikuti arah skor.
class SectorHeatmap extends StatelessWidget {
  const SectorHeatmap(this.sectors,
      {super.key,
      required this.on_select,
      this.selected,
      this.row_height = 68,
      this.compact = false,
      this.dim_others = true});

  final List<dynamic> sectors;
  final ValueChanged<String> on_select;
  final String? selected;
  final double row_height;

  /// Petak satu baris (nama dan skor) untuk dipakai sebagai filter di atas berita.
  final bool compact;

  /// false: selalu ada yang terpilih, jadi petak lain tidak boleh tampak nonaktif.
  final bool dim_others;

  @override
  Widget build(BuildContext context) {
    final sorted = [...sectors]..sort((a, b) => (b['n'] as num).compareTo(a['n'] as num));
    return LayoutBuilder(
      builder: (context, constraints) {
        // baris berisi 3, 4, lalu 4 petak di layar lebar; 2 di layar sempit
        final sizes = !compact
            ? (constraints.maxWidth >= 420 ? [3, 4, 4] : [2, 2, 2, 2, 2, 1])
            : constraints.maxWidth >= 760
                ? [5, 6]
                : constraints.maxWidth >= 480
                    ? [4, 4, 3]
                    : [3, 3, 3, 2];
        final rows = <List<dynamic>>[];
        var start = 0;
        for (final size in sizes) {
          if (start >= sorted.length) break;
          rows.add(sorted.sublist(start, min(start + size, sorted.length)));
          start += size;
        }
        // satu blok utuh dipisah garis 1px, bukan petak-petak lepas
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Column(
          spacing: 1,
          children: [
            for (final row in rows)
              SizedBox(
                height: !compact ? row_height : (constraints.maxWidth >= 480 ? 40 : 46),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 1,
                  children: [
                    for (final item in row)
                      Expanded(
                          flex: compact ? 1 : (item['n'] as num).toInt() + 8,
                          child: _tile(context, item, stacked: compact && constraints.maxWidth < 480)),
                  ],
                ),
              ),
          ],
        ));
      },
    );
  }

  Widget _tile(BuildContext context, dynamic item, {bool stacked = false}) {
    final text = Theme.of(context).textTheme;
    final name = item['sector'] as String;
    final s = item['s'] as num?;
    final arrow = s == null ? '' : (s >= 0.15 ? '↑ ' : (s <= -0.15 ? '↓ ' : '→ '));
    final fill = s == null ? surface : (s >= 0 ? heat_positive : heat_negative);
    // pilihan ditandai dengan meredupkan petak lain, bukan dengan bingkai
    final tile = AnimatedOpacity(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutQuart,
      // 0,58: petak lain mundur tapi teksnya masih terbaca
      opacity: !dim_others || selected == null || selected == name ? 1 : 0.58,
      child: Tooltip(
        message: '$name: ${s == null ? 'no news' : '${score(s)}, ${articles(item['n'] as num)}'}',
        child: Tappable(
          on_tap: () => on_select(name),
          selected: selected == name,
          color: fill,
          hover: Colors.white10,
          corner: 0,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: compact ? 4 : 6),
            child: compact
                // diperkecil kalau petaknya sempit (HP), tidak pernah terpotong
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    // HP: nama di atas skor, supaya ukuran huruf semua petak sama
                    child: Flex(
                        direction: stacked ? Axis.vertical : Axis.horizontal,
                        mainAxisSize: MainAxisSize.min,
                        spacing: stacked ? 0 : 8,
                        children: [
                          Text(short_sector(name), style: text.labelMedium),
                          Text(s == null ? '–' : '$arrow${score(s)}', style: display_style(size_meta)),
                        ]),
                  )
                : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(short_sector(name), style: text.labelMedium),
                  if (!dim_others && selected == name) const Icon(Icons.arrow_drop_down, size: 18, color: ink),
                ]),
                Text(s == null ? '–' : '$arrow${score(s)}', style: display_style(size_heading)),
                Text('${item['n']} news', style: text.bodySmall!.copyWith(color: ink)),
              ]),
            ),
          ),
        ),
      ),
    );
    return tile;
  }
}

const ticker_height = 46.0;

/// Pita harga berjalan. Berhenti saat disorot dan bisa dijeda.
class TickerTape extends StatefulWidget {
  const TickerTape({super.key});

  @override
  State<TickerTape> createState() => _TickerTapeState();
}

class _TickerTapeState extends State<TickerTape> with SingleTickerProviderStateMixin {
  // posisi dan status jeda dipertahankan saat pindah halaman
  static var offset = 0.0;
  // tiap halaman membuat pita baru; data terakhir dipakai supaya tidak berkedip "Loading"
  static List<Quote>? latest;

  late final scroll = ScrollController(initialScrollOffset: offset);
  late final Ticker ticker = createTicker(step);
  var last = Duration.zero;
  var hovered = false;
  late final quotes = load_quotes().then((value) => latest = value);

  @override
  void initState() {
    super.initState();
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
    ticker.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
      height: ticker_height,
      // kaca: tembus pandang, tepi atas dan bawah menangkap cahaya
      decoration: BoxDecoration(
          color: surface.withValues(alpha: 0.5),
          border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.12)))),
      // InkWell butuh Material sendiri karena latarnya bukan Material
      child: Material(
        type: MaterialType.transparency,
        child: FutureBuilder<List<Quote>>(
        future: quotes,
        initialData: latest,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return Center(
              child: Text(
                snapshot.hasError ? 'Prices could not be loaded' : 'Loading prices…',
                style: text.bodySmall!.copyWith(color: Colors.white),
              ),
            );
          }
          return Row(
            children: [
              IconButton(
                tooltip: motion_paused.value ? 'Play ticker' : 'Pause ticker',
                color: Colors.white,
                icon: Icon(motion_paused.value ? Icons.play_arrow : Icons.pause, size: 18),
                onPressed: () => setState(() => motion_paused.value = !motion_paused.value),
              ),
              Expanded(
                child: MouseRegion(
                  onEnter: (_) => hovered = true,
                  onExit: (_) => hovered = false,
                  child: ScrollConfiguration(
                    // bisa diseret dengan mouse, bukan hanya sentuhan
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
                    child: ListView.builder(
                      controller: scroll,
                      scrollDirection: Axis.horizontal,
                      itemBuilder: (context, index) => _item(context, data[index % data.length]),
                    ),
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          spacing: 8,
          children: [
            StockLogo(quote.ticker, size: 24),
            Text(quote.ticker, style: display_style(size_meta, color: Colors.white)),
            Text(
              usd(quote.close),
              style: display_style(size_meta, weight: FontWeight.w500, color: Colors.white),
            ),
            Text(
              '${up ? '↑' : '↓'} ${percent(quote.change.abs(), 2)}',
              style: display_style(size_meta, color: up ? gain : loss),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daftar peringkat di dalam panel.
class RankPanel extends StatelessWidget {
  const RankPanel({super.key, required this.title, required this.rows, this.subtitle, this.more});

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
              child: TextButton(onPressed: () => Navigator.pushNamed(context, more!), child: const Text('See all')),
            ),
        ],
      ),
    );
  }
}
