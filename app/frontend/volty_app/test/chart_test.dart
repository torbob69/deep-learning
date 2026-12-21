import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'extras_mock.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'wind_app.dart';
import 'package:volty_app/main.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/charts.dart';
import 'package:volty_app/widgets/common.dart' show TextTab;
import 'package:volty_app/widgets/day_news.dart';
import 'package:volty_app/widgets/price_chart.dart';
import 'fake_auth.dart';

String day_of(int i) => DateTime.utc(2026, 1, 1).add(Duration(days: i)).toIso8601String().substring(0, 10);

final prices = [
  for (var i = 0; i < 200; i++)
    {
      'day': day_of(i),
      'open': 100 + i % 7,
      'high': 112 + i % 5,
      'low': 95 - i % 3,
      'close': 100 + i % 11,
      'volume': 1000000 + i * 5000,
    }
];

Map<String, dynamic> article(int id, double score) => {
      'id': id,
      'title': 'Headline number $id with enough words to wrap over more than one line in a narrow popup',
      'url': 'https://example.com/$id',
      'source': 'wire',
      'published_at': '2026-07-18T0${id % 9}:00:00+00:00',
      'label': score > 0 ? 'positive' : 'negative',
      'score': score,
      'confidence': 0.9,
      'tickers': ['NVDA'],
    };

/// Server baru: menghormati `day`. [ignores_day] meniru server lama.
Object respond(Uri url, {bool ignores_day = false}) {
  final path = url.path;
  final query = url.queryParameters;
  if (path == '/stocks') {
    return [
      {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'}
    ];
  }
  if (path == '/news/today') {
    return {
      'sentiment_day': ignores_day ? '2026-07-19' : query['day'] ?? '2026-07-19',
      'updated_at': '2026-07-19T10:00:00+00:00',
      'items': [for (var i = 1; i <= 8; i++) article(i, i / 10 * (i.isEven ? 1 : -1))],
    };
  }
  if (path == '/stocks/live-sentiment') return {'items': []};
  if (path == '/paper/account') {
    return {
      'cash': 99000.0, 'initial_cash': 100000.0, 'equity': 100040.0, 'pnl': 40.0, 'realized_pnl': 0.0,
      'positions': [
        {'ticker': 'NVDA', 'qty': 10, 'avg_cost': 100.0, 'price': 104.0, 'price_source': 'IEX', 'value': 1040.0, 'unrealized': 40.0}
      ],
      'open_orders': 1, 'notify': 'ab' * 16, 'market_open': true, 'note': 'Virtual money for education.',
    };
  }
  if (path == '/paper/orders') {
    return {
      'orders': [
        {'id': 'o1', 'ticker': 'NVDA', 'side': 'sell', 'type': 'stop', 'qty': 10, 'limit_price': null, 'stop_price': 95.0,
         'status': 'open', 'reason': null, 'fill_price': null, 'fill_bar_ts': null, 'created_at': '2026-07-17T14:00:00+00:00'}
      ]
    };
  }
  if (path == '/paper/trades') {
    return {
      'trades': [
        {'ticker': 'NVDA', 'side': 'buy', 'qty': 10, 'price': 100.0, 'bar_ts': '2026-07-17T13:30:00+00:00',
         'realized_pnl': null, 'executed_at': '2026-07-17T13:36:00+00:00'}
      ]
    };
  }
  if (path == '/stocks/live-prices') {
    return {
      'items': [
        {'ticker': 'NVDA', 'price': 104.0, 'ts': '2026-07-17T19:55:00+00:00', 'session_day': '2026-07-17',
         'prev_close': 100.0, 'prev_close_day': '2026-07-16', 'stale': false}
      ]
    };
  }
  if (path == '/stocks/NVDA/intraday') {
    return {
      'bars': [
        for (var i = 0; i < 20; i++)
          {'ts': DateTime.utc(2026, 7, 17, 13, 30).add(Duration(minutes: 5 * i)).toIso8601String(),
           'open': 100 + i * 0.1, 'high': 101 + i * 0.1, 'low': 99.5 + i * 0.1, 'close': 100.5 + i * 0.1, 'volume': 5000 + i}
      ]
    };
  }
  if (path == '/stocks/NVDA') {
    return {
      'price': {'day': day_of(199), 'close': 101.0, 'change': 0.01},
      'sentiment': {'day': day_of(199), 's': 0.2, 'n': 8, 'badge': 'positive', 'few_news': false},
      'volatility': {'as_of_day': day_of(199), 'sigma_1': 0.02, 'level': 'medium'},
    };
  }
  if (path.endsWith('/range')) {
    final h = int.parse(query['h']!);
    return {
      'as_of_day': day_of(199), 'p0_day': day_of(198), 'p0': 100.0, 'h': h, 'level': double.parse(query['level']!),
      'kappa': 1.2, 'low': 100.0 - h, 'high': 100.0 + h, 'low_accuracy': h >= 21,
    };
  }
  if (path.endsWith('/prices')) return {'prices': prices};
  if (path.endsWith('/sentiment')) {
    return {
      'series': [
        for (var i = 170; i < 200; i++) {'day': day_of(i), 's': (i % 5 - 2) / 5, 'n': 3}
      ]
    };
  }
  if (path.endsWith('/volatility')) {
    return {
      'series': [
        {'day': day_of(198), 'sigma': 0.02},
        {'day': day_of(199), 'sigma': 0.03}
      ]
    };
  }
  if (path == '/stoploss') {
    return {
      'entry_price': 101.0,
      'p0_day': day_of(199),
      'profiles': [
        {'profile': 'aggressive', 'distance': 0.25, 'stop_price': 75.75, 'hit_prob_1m': 0.05}
      ]
    };
  }
  final extra = respond_extras(path);
  if (extra != null) return extra;
  throw StateError('tidak di-mock: $path');
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

void serve({bool ignores_day = false, List<Uri>? log}) {
  Api.client = MockClient((request) async {
    log?.add(request.url);
    return http.Response(jsonEncode(respond(request.url, ignores_day: ignores_day)), 200);
  });
}

/// Digulir ke tengah dulu: di tepi atas tertutup pita harga.
Future<void> press(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Halaman saham membuka tab 1D (5 menit); lilin harian ada di rentang lain.
Future<void> to_daily(WidgetTester tester) => press(tester, find.text('1W'));

PriceChartState chart_state(WidgetTester tester) => tester.state<PriceChartState>(find.byType(PriceChart));

final plot = find.byKey(const ValueKey('price-plot'));

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Auth.instance = signed_in_auth();
    Api.watchlist.value = [];
    serve();
  });

  test('jendela grafik: rentang, zoom, geser, dan batasnya', () {
    expect(ChartWindow.latest(21, 100, 105), const ChartWindow(79, 105));
    // data lebih pendek daripada rentang yang diminta
    expect(ChartWindow.latest(63, 10, 10), const ChartWindow(0, 10));
    const window = ChartWindow(40, 80);
    // titik jangkar tetap di tempatnya
    expect(window.zoom(0.5, 0.25, 100), const ChartWindow(45, 65));
    expect(window.zoom(10, 0.5, 100), const ChartWindow(0, 100));
    expect(window.zoom(0.001, 0, 100), const ChartWindow(40, 45));
    expect(window.pan(1000, 100), const ChartWindow(60, 100));
    expect(window.pan(-1000, 100), const ChartWindow(0, 40));
    // geser jari ke kanan membuka data yang lebih lama
    expect(window.pinch(0.5, 0.75, 1, 100), const ChartWindow(30, 70));
    expect(const ChartWindow(0, 3).zoom(0.5, 0.5, 3), const ChartWindow(0, 3));
  });

  test('moving average kosong sampai datanya cukup', () {
    expect(moving_average([1, 2, 3, 4, 5], 3), [null, null, 2, 3, 4]);
    expect(moving_average([1, 2], 3), [null, null]);
  });

  test('pita rentang berangkat dari p0_day dan diinterpolasi antar horizon', () {
    final candles = [for (final row in prices) Candle.from(row)];
    final forecast = build_forecast([
      respond(Uri.parse('/stocks/NVDA/range?h=1&level=0.8')),
      respond(Uri.parse('/stocks/NVDA/range?h=5&level=0.8')),
    ], candles)!;
    expect(forecast.start, 198);
    expect(forecast.h, 5);
    expect(forecast.end, 203);
    expect(forecast.low, [100, 99, 98, 97, 96, 95]);
    expect(forecast.high.last, 105);
    // server lama tanpa p0_day: close terakhir sebelum as_of_day
    final old = {...respond(Uri.parse('/x/range?h=1&level=0.8')) as Map<String, dynamic>}..remove('p0_day');
    expect(build_forecast([old], candles)!.start, 198);
    expect(build_forecast([old], const []), isNull);
  });

  test('berita per hari: dicache, dan ditolak kalau server mengirim hari lain', () async {
    final log = <Uri>[];
    serve(log: log);
    expect(await Api.day_news('2026-07-10', 'NVDA'), hasLength(8));
    await Api.day_news('2026-07-10', 'NVDA');
    expect(log, hasLength(1));
    expect(log.single.queryParameters, {'day': '2026-07-10', 'ticker': 'NVDA'});
    Api.reset_cache();
    serve(ignores_day: true);
    expect(await Api.day_news('2026-07-10'), isNull);
  });

  testWidgets('grafik harga: roda, seret, klik ganda, dan keyboard', (tester) async {
    screen(tester, const Size(900, 700));
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(wind_app(
        theme: volty_theme(),
        home: Scaffold(
          body: SelectionArea(
            child: SingleChildScrollView(
              controller: scroll,
              child: Column(children: [
                PriceChart(ticker: 'NVDA', candles: [for (final row in prices) Candle.from(row)]),
                const SizedBox(height: 900),
              ]),
            ),
          ),
        )));
    await settle(tester);
    final state = chart_state(tester);
    expect(state.window, const ChartWindow(137, 200));

    // roda memperbesar grafik, halaman tidak ikut bergulir
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    mouse.hover(tester.getCenter(plot));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await tester.pump();
    expect(state.window.span, lessThan(63));
    expect(scroll.offset, 0);

    final before = state.window;
    await tester.drag(plot, const Offset(200, 0), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.window.start, lessThan(before.start));

    await tester.tap(plot);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(plot);
    await settle(tester);
    expect(state.window, const ChartWindow(137, 200));

    await tester.tap(find.text('1W'));
    await settle(tester);
    expect(state.window, const ChartWindow(195, 200));

    await tester.tap(plot);
    await tester.pump(const Duration(milliseconds: 400));
    final at = state.cursor!;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(state.cursor, at - 1);

    await tester.tap(find.text('MA 20'));
    await tester.tap(find.text('MA 50'));
    await settle(tester);
    expect(find.textContaining('MA 50', findRichText: true), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('grafik harga di layar sentuh: usap tegak menggulir halaman, mendatar menggeser, cubit memperbesar',
      (tester) async {
    screen(tester, const Size(360, 700));
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(wind_app(
        theme: volty_theme(),
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(children: [
              PriceChart(ticker: 'NVDA', candles: [for (final row in prices) Candle.from(row)], height: 320),
              const SizedBox(height: 900),
            ]),
          ),
        )));
    await settle(tester);
    final state = chart_state(tester);
    final start = state.window;

    await tester.timedDrag(plot, const Offset(0, -150), const Duration(milliseconds: 200));
    await settle(tester);
    expect(scroll.offset, greaterThan(0));
    expect(state.window, start);
    scroll.jumpTo(0);
    await tester.pump();

    await tester.timedDrag(plot, const Offset(120, 0), const Duration(milliseconds: 200));
    await settle(tester);
    expect(state.window.start, lessThan(start.start));
    expect(state.window.span, closeTo(start.span, 1e-6));

    final center = tester.getCenter(plot);
    final left = await tester.startGesture(center - const Offset(30, 0), pointer: 7);
    final right = await tester.startGesture(center + const Offset(30, 0), pointer: 8);
    for (var i = 0; i < 6; i++) {
      await left.moveBy(const Offset(-15, 0));
      await right.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await left.up();
    await right.up();
    await settle(tester);
    expect(state.window.span, lessThan(start.span));
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('rentang di chart menentukan horizon forecast', (tester) async {
    screen(tester, const Size(1280, 900));
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
    await settle(tester);
    await to_daily(tester);
    expect(chart_state(tester).widget.forecast!.h, 5);
    await press(tester, find.text('1M'));
    expect(chart_state(tester).widget.forecast!.h, 21);
    await press(tester, find.text('3M'));
    expect(chart_state(tester).widget.forecast!.h, 63);
    // longer ranges only zoom out: the forecast, and with it the band, stops at 3 months
    await press(tester, find.text('1Y'));
    expect(chart_state(tester).widget.forecast!.h, 63);
    expect(chart_state(tester).preset, '1Y');
    expect(find.text('6M'), findsOneWidget);
    expect(find.text('5Y'), findsOneWidget);
    // panel Price range menunjukkan horizon yang sama
    await press(tester, find.text('Price range'));
    expect(find.textContaining('3 months after'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('saran stop-loss dipasang sebagai order stop lewat tiket, bukan tab', (tester) async {
    screen(tester, const Size(1280, 900));
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
    await settle(tester);
    expect(find.text('Trade'), findsNothing);
    await press(tester, find.text('Stop-loss'));
    await press(tester, find.text('Set as stop order'));
    // tiket terbuka dengan jual + stop, harga stop terisi, dan jumlah = seluruh posisi
    expect(find.text('Order NVDA'), findsOneWidget);
    expect(find.widgetWithText(TextField, '75.75'), findsOneWidget);
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Next'), findsOneWidget);
    await unmount(tester);
  });

  for (final width in [320.0, 899.0, 900.0, 1100.0, 1600.0]) {
    testWidgets('halaman saham: tiga tab di lebar $width', (tester) async {
      screen(tester, Size(width, 900));
      await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
      await settle(tester);
      await to_daily(tester);

      final chart = tester.getTopLeft(find.byType(PriceChart));
      final tabs = tester.getTopLeft(find.text('Price range'));
      if (width >= 900) {
        expect(tabs.dx, greaterThan(chart.dx));
      } else {
        expect(chart.dy, lessThan(tabs.dy));
      }
      expect(find.textContaining('Headline number 1'), findsOneWidget);
      expect(find.text('Calculate stop-loss'), findsNothing);

      await press(tester, find.text('Price range'));
      expect(find.textContaining('Headline number 1'), findsNothing);
      expect(find.textContaining('A newer price exists'), findsOneWidget);
      expect(chart_state(tester).widget.forecast!.h, 5);
      await press(tester, find.text('1 month'));
      expect(chart_state(tester).widget.forecast!.h, 21);
      expect(find.textContaining('Less accurate'), findsOneWidget);
      expect(find.textContaining('Measured from'), findsOneWidget);

      await press(tester, find.text('Stop-loss'));
      expect(find.textContaining('(maximum)'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Empty = latest close'), '123');
      // isian tidak hilang setelah pindah tab
      await press(tester, find.widgetWithText(TextTab, 'News'));
      await press(tester, find.text('Stop-loss'));
      expect(find.text('123'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Try again'), findsNothing);
      await unmount(tester);
    });
  }

  Widget popup_app({String? ticker}) => wind_app(
      theme: volty_theme(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomRight,
          child: SizedBox(
            width: 300,
            child: DayNewsChart(
              ticker: ticker,
              days: [day_of(1), day_of(2), day_of(3)],
              plot_height: 120,
              chart: (held, on_hover, on_tap, on_exit) => Chart(
                description: 'Sentiment',
                height: 120,
                x_labels: const ['a', 'b', 'c'],
                bars: const [0.2, -0.4, 0.6],
                bar_limit: 1,
                format: (value) => '$value',
                held: held,
                on_hover: on_hover,
                on_tap: on_tap,
                on_exit: on_exit,
              ),
            ),
          ),
        ),
      ));

  Offset on_plot(WidgetTester tester) => tester.getTopLeft(find.byType(Chart)) + const Offset(280, 60);

  for (final width in [320.0, 1280.0]) {
    testWidgets('popup berita: tetap di dalam layar, tertutup oleh Escape dan ketukan di luar, lebar $width',
        (tester) async {
      screen(tester, Size(width, 600));
      await tester.pumpWidget(popup_app());
      await tester.pumpAndSettle();
      await tester.tapAt(on_plot(tester));
      await settle(tester);
      // pasar: lima skor terkuat saja
      expect(find.textContaining('Headline number'), findsNWidgets(5));
      expect(find.textContaining('Headline number 8'), findsOneWidget);
      expect(find.textContaining('Headline number 1 '), findsNothing);
      expect(find.text('3 articles more that day'), findsOneWidget);
      final box = tester.getRect(find.ancestor(of: find.byTooltip('Close (Esc)'), matching: find.byType(Material)).first);
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(width));
      expect(box.bottom, lessThanOrEqualTo(600));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.textContaining('Headline number'), findsNothing);

      await tester.tapAt(on_plot(tester));
      await settle(tester);
      expect(find.textContaining('Headline number'), findsWidgets);
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();
      expect(find.textContaining('Headline number'), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  testWidgets('popup berita: terbuka saat disorot dan tetap terbuka saat kursor masuk ke dalamnya', (tester) async {
    screen(tester, const Size(900, 700));
    await tester.pumpWidget(popup_app(ticker: 'NVDA'));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(on_plot(tester));
    await settle(tester);
    // satu saham: semua beritanya
    expect(find.textContaining('Headline number'), findsNWidgets(8));

    await mouse.moveTo(tester.getCenter(find.byTooltip('Close (Esc)')));
    await settle(tester);
    expect(find.textContaining('Headline number'), findsWidgets);

    await mouse.moveTo(Offset.zero);
    await settle(tester);
    expect(find.textContaining('Headline number'), findsNothing);
    await mouse.removePointer();
    await unmount(tester);
  });

  testWidgets('popup berita: server lama tidak menampilkan berita hari lain', (tester) async {
    screen(tester, const Size(900, 700));
    serve(ignores_day: true);
    await tester.pumpWidget(popup_app());
    await tester.pumpAndSettle();
    await tester.tapAt(on_plot(tester));
    await settle(tester);
    expect(find.text('News for this day is not available'), findsOneWidget);
    expect(find.textContaining('Headline number'), findsNothing);
    await unmount(tester);
  });
}
