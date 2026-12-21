import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'auth.dart';

// Ganti saat build: --dart-define=API_URL=https://api.contoh.com
const api_url = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');

// Pesan error backend berbahasa Indonesia; diterjemahkan di sini. Yang tidak dikenal tampil apa adanya.
const _backend_messages = {
  'body terlalu besar': 'The request is too large.',
  'terjadi kesalahan pada server': 'Something went wrong on the server.',
  'terlalu banyak permintaan': 'Too many requests. Please try again in a minute.',
  'antrean simulasi penuh': 'The simulation queue is full. Please try again later.',
  'simulasi gagal dijalankan': 'The simulation failed to run.',
  'simulasi tidak ditemukan': 'Simulation not found.',
  'saham tidak ditemukan': 'Stock not found.',
  'headline tidak ditemukan': 'Headline not found.',
  'model sentimen belum siap': 'The sentiment model is not ready yet. Please try again shortly.',
  'forecast belum': 'The forecast is not available yet.',
  'histori volatilitas belum tersedia': 'Volatility history is not available yet.',
  'harga belum tersedia': 'Price data is not available yet.',
  'histori harga belum cukup': 'Not enough price history for this start date.',
  'tanggal mulai bukan hari bursa': 'The start date is not a trading day.',
  'harga asli belum cukup': 'Not enough actual prices for this horizon. Pick an earlier date.',
  'kappa belum tersedia': 'No forecast correction yet for this date. Pick a later start date.',
  'start_date di luar rentang': 'The start date is out of range.',
  'pasar sedang tutup': 'Market closed. Opens 09:30 New York.',
  'harga live belum tersedia': 'There is no fresh live price yet. Try again in a minute.',
  'jumlah saham tidak cukup': 'You do not hold enough shares for this order.',
  'saldo tidak cukup': 'Not enough virtual cash for this order.',
  'terlalu banyak order yang menunggu': 'Too many waiting orders (the limit is 20). Cancel one first.',
  'order tidak ditemukan': 'The order was not found or is already finished.',
  'token google tidak valid': 'Sign-in failed. Try again.',
  'email belum terverifikasi': 'Your Google email is not verified yet.',
  'login google belum tersedia': 'Google sign-in is not available right now. Please try again later.',
  'login ulang diperlukan': 'Sign out and sign in again, then delete your account within 10 minutes.',
  'login diperlukan': 'Please sign in to continue.',
  'nama pengguna tidak valid': 'That username is not allowed.',
  'akun latihan tidak ditemukan': 'Your practice account was not found.',
};

String english_error(String message) {
  final lower = message.toLowerCase();
  for (final entry in _backend_messages.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return message;
}

class ApiError implements Exception {
  ApiError(this.message, [this.status]);

  final String message;
  final int? status;

  @override
  String toString() => message;
}

class Api {
  static http.Client client = http.Client();
  static String client_id = '';
  static Future<List<dynamic>>? _stocks;

  static Future<void> load_client_id() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('client_id');
    if (id == null) {
      final random = Random.secure();
      id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
      await prefs.setString('client_id', id);
    }
    client_id = id;
    watchlist.value = prefs.getStringList('watchlist') ?? [];
  }

  static Future<dynamic> get(String path, [Map<String, String>? query, Map<String, String>? headers]) {
    final token = Auth.instance.token;
    return _send(
        () => client.get(Uri.parse('$api_url$path').replace(queryParameters: query), headers: _with_bearer(headers, token)),
        token);
  }

  /// [signed] false: tanpa token sesi, mis. saat menukar ID token Google.
  static Future<dynamic> post(String path, Map<String, dynamic> body, [Map<String, String>? headers, bool signed = true]) {
    final token = signed ? Auth.instance.token : null;
    return _send(
        () => client.post(Uri.parse('$api_url$path'),
            headers: _with_bearer({'Content-Type': 'application/json', ...?headers}, token), body: jsonEncode(body)),
        token);
  }

  static Future<dynamic> patch(String path, Map<String, dynamic> body) {
    final token = Auth.instance.token;
    return _send(
        () => client.patch(Uri.parse('$api_url$path'),
            headers: _with_bearer({'Content-Type': 'application/json'}, token), body: jsonEncode(body)),
        token);
  }

  static Map<String, String>? _with_bearer(Map<String, String>? headers, String? token) {
    if (token == null) return headers;
    return {...?headers, 'Authorization': 'Bearer $token'};
  }

  static Future<dynamic> _send(Future<http.Response> Function() request, String? token) async {
    http.Response response;
    try {
      response = await request().timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiError('No connection. Try again.');
    }
    if (response.statusCode == 401 && token != null) Auth.instance.expired(token);
    if (response.statusCode == 204 || (response.bodyBytes.isEmpty && response.statusCode < 400)) return null;
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw ApiError('Couldn’t read the server response.', response.statusCode);
    }
    if (response.statusCode >= 400) {
      final detail = body is Map ? body['detail'] : null;
      throw ApiError(detail is String ? english_error(detail) : 'Request failed (${response.statusCode}).', response.statusCode);
    }
    return body;
  }

  static Future<List<dynamic>> stocks() {
    return _stocks ??= get('/stocks').then((value) {
      for (final stock in value as List<dynamic>) {
        directory[stock['ticker'] as String] = stock as Map<String, dynamic>;
      }
      return value;
    }).catchError((Object error) {
      _stocks = null;
      throw error;
    });
  }

  /// Nama dan sektor per ticker, terisi setelah stocks() selesai.
  static final directory = <String, Map<String, dynamic>>{};

  /// Saham di luar 50 inti (tier 'extended') tidak ada di stocks(); namanya dicatat dari /stocks/browse dan /stocks/{ticker}.
  static void remember(Map<String, dynamic> stock) {
    final ticker = stock['ticker'], name = stock['name'];
    if (ticker is! String || name is! String) return;
    directory.putIfAbsent(ticker, () => {'ticker': ticker, 'name': name, 'sector': stock['sector'], 'tier': stock['tier']});
  }
  static final _month_prices = <String, Future<List<dynamic>>>{};

  /// Harga 45 hari untuk sparkline.
  // ponytail: satu permintaan per saham (50); ganti dengan endpoint ringkasan kalau terasa lambat
  static Future<List<dynamic>> month_prices(String ticker) {
    return _month_prices[ticker] ??= () async {
      final from = DateTime.now().toUtc().subtract(const Duration(days: 45)).toIso8601String().substring(0, 10);
      try {
        final data = await get('/stocks/$ticker/prices', {'from': from});
        return data['prices'] as List<dynamic>;
      } catch (_) {
        _month_prices.remove(ticker);
        rethrow;
      }
    }();
  }

  static final _month_sentiment = <String, Future<List<dynamic>>>{};

  /// Sentimen harian 30 hari satu saham, untuk grafik sentimen pasar.
  static Future<List<dynamic>> month_sentiment(String ticker) {
    return _month_sentiment[ticker] ??= () async {
      try {
        final data = await get('/stocks/$ticker/sentiment', {'days': '30'});
        return data['series'] as List<dynamic>;
      } catch (_) {
        _month_sentiment.remove(ticker);
        rethrow;
      }
    }();
  }

  static final _details = <String, Future<Map<String, dynamic>>>{};

  /// GET /stocks/{ticker}: harga, sentimen harian, meter volatilitas.
  static Future<Map<String, dynamic>> detail(String ticker) {
    return _details[ticker] ??= () async {
      try {
        final info = await get('/stocks/$ticker') as Map<String, dynamic>;
        remember(info);
        return info;
      } catch (_) {
        _details.remove(ticker);
        rethrow;
      }
    }();
  }

  static final _day_news = <String, Future<Map<String, dynamic>>>{};

  /// Berita satu hari sentimen (YYYY-MM-DD), seluruh pasar atau satu saham.
  /// null kalau server menjawab dengan hari lain (server lama mengabaikan `day`).
  static Future<List<dynamic>?> day_news(String day, [String? ticker]) async {
    final key = '$day ${ticker ?? ''}';
    final request = _day_news[key] ??= () async {
      try {
        return await get('/news/today', {'day': day, 'ticker': ?ticker}) as Map<String, dynamic>;
      } catch (_) {
        _day_news.remove(key);
        rethrow;
      }
    }();
    final data = await request;
    if (data['sentiment_day'] == day) return data['items'] as List<dynamic>;
    _day_news.remove(key);
    return null;
  }

  static Future<List<dynamic>>? _news_days;

  /// Hari sentimen yang punya berita, terbaru dulu: [{day, count}].
  static Future<List<dynamic>> news_days() {
    return _news_days ??= get('/news/days').then((value) => value['days'] as List<dynamic>).catchError((Object error) {
      _news_days = null;
      throw error;
    });
  }

  static var _search_seq = 0;

  /// Pencarian seluruh berita (tanpa cache). null kalau sudah ada pencarian yang lebih baru,
  /// supaya jawaban lama yang lebih lambat tidak menimpa yang baru.
  static Future<Map<String, dynamic>?> search_news(String query, int page) async {
    final mine = ++_search_seq;
    try {
      final data = await get('/news/search', {'q': query, 'page': '$page'}) as Map<String, dynamic>;
      return mine == _search_seq ? data : null;
    } catch (_) {
      if (mine != _search_seq) return null;
      rethrow;
    }
  }

  static void clear_market_cache() {
    _news_days = null;
    _day_news.clear();
    _month_prices.clear();
    _month_sentiment.clear();
    _details.clear();
  }

  static void reset_cache() {
    _stocks = null;
    clear_market_cache();
  }

  /// Watchlist disimpan di perangkat, tanpa login.
  static final watchlist = ValueNotifier<List<String>>([]);

  static Future<void> toggle_watch(String ticker) async {
    final next = [...watchlist.value];
    next.contains(ticker) ? next.remove(ticker) : next.add(ticker);
    watchlist.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('watchlist', next);
  }

  /// Naik tiap kali koneksi WebSocket bersama tersambung (termasuk sesudah putus): tanda untuk mengisi lubang lewat REST.
  static final connections = ValueNotifier<int>(0);

  /// Selesai saat koneksi bersama sudah berlangganan, atau setelah [timeout].
  static Future<void> when_ready([Duration timeout = const Duration(seconds: 3)]) => _Hub.ready(timeout);

  /// Event dari /ws lewat satu koneksi bersama; topik dihitung per pendengar.
  static Stream<Map<String, dynamic>> events(List<String> topics) => _Hub.listen(topics);
}

class _Listener {
  _Listener(this.topics, this.controller);

  final Set<String> topics;
  final StreamController<Map<String, dynamic>> controller;
}

/// Satu koneksi untuk seluruh aplikasi. Topik yang diminta server adalah gabungan topik semua pendengar;
/// koneksi ditutup saat pendengar terakhir pergi. Menyambung ulang dengan jeda 1, 2, 4 ... 30 detik.
class _Hub {
  static final listeners = <_Listener>[];
  static WebSocketChannel? channel;
  static Timer? retry, resubscribe;
  static var delay = 1;
  static var generation = 0;
  static var connected = false;
  static int? last_event_id;
  static Set<String> sent = {};
  static var ready_signal = Completer<void>();

  static Set<String> wanted() => {for (final listener in listeners) ...listener.topics};

  static Stream<Map<String, dynamic>> listen(List<String> topics) {
    late final StreamController<Map<String, dynamic>> controller;
    late final _Listener listener;
    controller = StreamController<Map<String, dynamic>>(
      onListen: () {
        listeners.add(listener);
        sync();
      },
      onCancel: () {
        listeners.remove(listener);
        sync();
      },
    );
    listener = _Listener(topics.toSet(), controller);
    return controller.stream;
  }

  static Future<void> ready(Duration timeout) async {
    if (connected) return;
    await ready_signal.future.timeout(timeout, onTimeout: () {});
  }

  static void sync() {
    if (listeners.isEmpty) {
      close();
    } else if (channel == null && !(retry?.isActive ?? false)) {
      connect();
    } else if (connected && !setEquals(wanted(), sent)) {
      // beberapa pendengar bisa berganti sekaligus saat pindah halaman; server membatasi 10 pesan per menit
      resubscribe?.cancel();
      resubscribe = Timer(const Duration(milliseconds: 300), send_topics);
    }
  }

  static void close() {
    generation++;
    retry?.cancel();
    resubscribe?.cancel();
    channel?.sink.close();
    channel = null;
    connected = false;
    sent = {};
    delay = 1;
    if (ready_signal.isCompleted) ready_signal = Completer<void>();
  }

  static void send_topics() {
    final topics = wanted();
    if (channel == null || !connected || topics.isEmpty) return;
    sent = topics;
    channel!.sink.add(jsonEncode({'action': 'subscribe', 'topics': topics.toList(), 'last_event_id': ?last_event_id}));
  }

  static void reconnect(int mine) {
    if (mine != generation) return;
    connected = false;
    channel = null;
    if (ready_signal.isCompleted) ready_signal = Completer<void>();
    if (listeners.isEmpty) return;
    retry?.cancel();
    retry = Timer(Duration(seconds: delay), connect);
    delay = min(delay * 2, 30);
  }

  static Future<void> connect() async {
    final mine = ++generation;
    try {
      final socket = WebSocketChannel.connect(Uri.parse('${api_url.replaceFirst('http', 'ws')}/ws'));
      channel = socket;
      await socket.ready;
      if (mine != generation) {
        socket.sink.close();
        return;
      }
      connected = true;
      send_topics();
      if (!ready_signal.isCompleted) ready_signal.complete();
      Api.connections.value++;
      socket.stream.listen(dispatch_message, onDone: () => reconnect(mine), onError: (_) => reconnect(mine), cancelOnError: true);
    } catch (_) {
      reconnect(mine);
    }
  }

  static String? topic_of(Map<String, dynamic> event) {
    final type = '${event['type']}';
    if (type.startsWith('sim.')) return 'sim:${(event['data'] as Map?)?['job_id']}';
    return switch (type) {
      'news.updated' => 'news',
      'forecast.updated' => 'forecast',
      'price.updated' => 'price',
      // payload cuma token acak; datanya diambil lewat REST dengan X-Client-Id
      'account.updated' => 'account:${(event['data'] as Map?)?['account']}',
      _ => null,
    };
  }

  static void dispatch_message(dynamic message) {
    delay = 1;
    final event = jsonDecode(message as String) as Map<String, dynamic>;
    if (event['type'] == 'ping') return;
    last_event_id = event['id'] as int?;
    if ('${event['type']}'.startsWith('news')) {
      Api._day_news.clear();
      Api._news_days = null;
    }
    final topic = topic_of(event);
    for (final listener in [...listeners]) {
      if (topic != null && listener.topics.contains(topic) && !listener.controller.isClosed) {
        listener.controller.add(event);
      }
    }
  }
}
