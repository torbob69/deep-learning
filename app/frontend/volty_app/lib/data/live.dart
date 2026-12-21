import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'api.dart';
import 'format.dart';

/// Daylight saving AS: Minggu kedua Maret 07:00 UTC sampai Minggu pertama November 06:00 UTC.
bool ny_dst(DateTime utc) {
  DateTime sunday(int month, int nth, int hour) {
    final first = DateTime.utc(utc.year, month, 1);
    return DateTime.utc(utc.year, month, 1 + (7 - first.weekday) % 7 + 7 * (nth - 1), hour);
  }

  return !utc.isBefore(sunday(3, 2, 7)) && utc.isBefore(sunday(11, 1, 6));
}

/// Jam dinding New York (isUtc hanya penanda; nilainya sudah jam New York).
DateTime ny_wall(DateTime utc) {
  final moment = utc.toUtc();
  return moment.add(Duration(hours: ny_dst(moment) ? -4 : -5));
}

String ny_clock(DateTime utc) {
  final wall = ny_wall(utc);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(wall.hour)}:${two(wall.minute)}';
}

String ny_day(DateTime utc) {
  final wall = ny_wall(utc);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${wall.year}-${two(wall.month)}-${two(wall.day)}';
}

/// Buka sesi reguler (09:30 New York) pada hari New York dari [utc].
DateTime ny_session_open(DateTime utc) {
  final wall = ny_wall(utc);
  return DateTime.utc(wall.year, wall.month, wall.day, 9, 30).add(Duration(hours: ny_dst(utc.toUtc()) ? 4 : 5));
}

class LiveQuote {
  const LiveQuote(this.ticker, this.price, this.ts, this.session_day, this.prev_close, this.stale, [this.volume]);

  factory LiveQuote.from(Map<String, dynamic> row) => LiveQuote(
        row['ticker'] as String,
        (row['price'] as num).toDouble(),
        DateTime.parse(row['ts'] as String).toUtc(),
        row['session_day'] as String,
        (row['prev_close'] as num?)?.toDouble(),
        row['stale'] == true,
        (row['volume'] as num?)?.toInt(),
      );

  final String ticker;
  final double price;
  final DateTime ts;
  final String session_day;
  final double? prev_close;
  final bool stale;

  /// Saham IEX yang diperdagangkan di sesi terakhir; hanya berubah saat daftar dimuat ulang.
  final int? volume;

  double? get change => prev_close == null ? null : price / prev_close! - 1;
}

/// Harga live (bar 5 menit IEX) untuk tampilan saja. Terpisah dari harga harian: tidak pernah masuk
/// grafik harian, sparkline, atau layar 3D simulator.
class LivePrices {
  static final quotes = ValueNotifier<Map<String, LiveQuote>>({});
  static StreamSubscription<dynamic>? _subscription;
  static var _users = 0;
  static var _seen_connections = 0;

  static final _extra = <String, LiveQuote>{};

  /// /stocks/live-prices memuat 50 saham inti saja; harga saham lain datang dari halaman detailnya.
  static void track(LiveQuote quote) {
    _extra[quote.ticker] = quote;
    quotes.value = {...quotes.value, quote.ticker: quote};
  }

  static void start() {
    _users++;
    if (_subscription != null) return;
    _subscription = Api.events(['price']).listen(apply_event);
    _seen_connections = Api.connections.value;
    Api.connections.addListener(_reconnected);
    load();
  }

  static void stop() {
    if (_users > 0) _users--;
    if (_users > 0) return;
    _subscription?.cancel();
    _subscription = null;
    Api.connections.removeListener(_reconnected);
  }

  /// Sesudah koneksi putus, event yang terlewat tidak diulang server: ambil ulang lewat REST.
  static void _reconnected() {
    if (Api.connections.value == _seen_connections) return;
    _seen_connections = Api.connections.value;
    load();
  }

  static Future<void> load() async {
    try {
      final data = await Api.get('/stocks/live-prices') as Map<String, dynamic>;
      quotes.value = {
        ..._extra,
        for (final row in data['items'] as List) (row as Map<String, dynamic>)['ticker'] as String: LiveQuote.from(row),
      };
    } catch (_) {
      // harga live hanya pelengkap: kalau gagal, tampilan memakai harga harian
    }
  }

  @visibleForTesting
  static void apply_event(Map<String, dynamic> event) {
    if (event['type'] != 'price.updated') return;
    final next = {...quotes.value};
    for (final row in (event['data'] as Map)['bars'] as List) {
      final bar = row as Map<String, dynamic>;
      final ticker = bar['ticker'] as String;
      final ts = DateTime.parse(bar['ts'] as String).toUtc();
      final current = next[ticker];
      if (current == null || ts.isBefore(current.ts)) continue;
      if (ny_day(ts) != current.session_day) {
        // sesi baru: acuan close kemarin ikut berganti, ambil dari server
        load();
        return;
      }
      next[ticker] = LiveQuote(ticker, (bar['close'] as num).toDouble(), ts, current.session_day, current.prev_close, false, current.volume);
    }
    quotes.value = next;
  }

  /// "IEX, 12:30 NY"; di luar jam bursa ditambah hari sesi terakhir.
  static String note() {
    LiveQuote? newest;
    for (final quote in quotes.value.values) {
      if (newest == null || quote.ts.isAfter(newest.ts)) newest = quote;
    }
    return newest == null ? '' : note_for(newest);
  }

  static String note_for(LiveQuote quote) {
    final today = ny_day(DateTime.now().toUtc());
    final session = quote.session_day == today ? '' : 'last session ${short_date(quote.session_day)}, ';
    return 'IEX, $session${ny_clock(quote.ts)} NY';
  }
}

/// Membangun ulang isinya tiap harga live berubah, dan menyalakan pembaruan selama terpasang.
class LiveBuilder extends StatefulWidget {
  const LiveBuilder({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<LiveBuilder> createState() => _LiveBuilderState();
}

class _LiveBuilderState extends State<LiveBuilder> {
  @override
  void initState() {
    super.initState();
    LivePrices.start();
  }

  @override
  void dispose() {
    LivePrices.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, LiveQuote>>(valueListenable: LivePrices.quotes, builder: (context, _, _) => widget.builder(context));
}

/// Keterangan sumber dan jeda harga live, mis. "Prices: IEX, 12:30 NY".
class LiveNote extends StatelessWidget {
  const LiveNote({super.key});

  @override
  Widget build(BuildContext context) => LiveBuilder(builder: (context) {
        final note = LivePrices.note();
        if (note.isEmpty) return const SizedBox.shrink();
        return Text('Prices: $note. Change is against the previous close.',
            style: Theme.of(context).textTheme.bodySmall!.copyWith(color: muted));
      });
}
