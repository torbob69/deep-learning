import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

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

  static Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _send(() => client.get(Uri.parse('$api_url$path').replace(queryParameters: query)));

  static Future<dynamic> post(String path, Map<String, dynamic> body) => _send(() => client.post(
      Uri.parse('$api_url$path'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body)));

  static Future<dynamic> _send(Future<http.Response> Function() request) async {
    http.Response response;
    try {
      response = await request().timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiError('Can’t reach the server. Check your connection and try again.');
    }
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
        return await get('/stocks/$ticker') as Map<String, dynamic>;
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

  static void clear_market_cache() {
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

  /// Event dari /ws. Menyambung ulang sendiri dengan jeda 1, 2, 4 ... 30 detik.
  static Stream<Map<String, dynamic>> events(List<String> topics) {
    WebSocketChannel? channel;
    Timer? retry;
    var closed = false;
    var delay = 1;
    int? last_event_id;
    late final StreamController<Map<String, dynamic>> controller;

    Future<void> connect() async {
      void reconnect() {
        if (closed || (retry?.isActive ?? false)) return;
        retry = Timer(Duration(seconds: delay), connect);
        delay = min(delay * 2, 30);
      }

      try {
        final socket = WebSocketChannel.connect(Uri.parse('${api_url.replaceFirst('http', 'ws')}/ws'));
        channel = socket;
        await socket.ready;
        if (closed) {
          socket.sink.close();
          return;
        }
        socket.sink.add(jsonEncode({'action': 'subscribe', 'topics': topics, 'last_event_id': ?last_event_id}));
        socket.stream.listen((message) {
          delay = 1;
          final event = jsonDecode(message as String) as Map<String, dynamic>;
          if (event['type'] == 'ping' || closed) return;
          last_event_id = event['id'] as int?;
          if ('${event['type']}'.startsWith('news')) _day_news.clear();
          controller.add(event);
        }, onDone: reconnect, onError: (_) => reconnect(), cancelOnError: true);
      } catch (_) {
        reconnect();
      }
    }

    controller = StreamController<Map<String, dynamic>>(
      onListen: connect,
      onCancel: () {
        closed = true;
        retry?.cancel();
        channel?.sink.close();
      },
    );
    return controller.stream;
  }
}
