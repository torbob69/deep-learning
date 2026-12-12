import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wind_kit/wind_kit.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/format.dart';
import 'package:volty_app/features/simulator.dart';
import 'package:volty_app/main.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/charts.dart' show nice_ticks;
import 'package:volty_app/widgets/compare.dart';
import 'package:volty_app/widgets/market.dart';
import 'package:volty_app/widgets/motion.dart';
import 'package:volty_app/widgets/glass.dart' show GlassSurface;
import 'package:volty_app/widgets/intraday_chart.dart' show IntradayChart;
import 'package:volty_app/widgets/price_chart.dart' show Candle;
import 'package:volty_app/widgets/office3d_native.dart' show asset_for;
import 'package:volty_app/widgets/search.dart';
import 'package:volty_app/widgets/skeleton.dart';
import 'package:volty_app/widgets/pulse.dart';

const news = {
  'sentiment_day': '2026-12-07',
  'updated_at': '2026-12-07T10:00:00+00:00',
  'items': [
    {
      'id': 1,
      'title': 'Bank of America Reaffirms Buy Rating on Amazon with a very long headline that wraps',
      'url': 'https://example.com',
      'source': 'fiscal.ai',
      'published_at': '2026-12-07T02:00:00+00:00',
      'label': 'positive',
      'score': 0.9,
      'confidence': 0.95,
      'tickers': ['AMZN', 'BAC'],
    }
  ],
};

Object respond(String path, Map<String, String> query) {
  if (path == '/stocks') {
    return [
      {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'},
      {'ticker': 'AMD', 'name': 'Advanced Micro Devices With A Long Name', 'sector': 'Information Technology'},
      {'ticker': 'COST', 'name': 'Costco Wholesale', 'sector': 'Consumer Staples'},
    ];
  }
  if (path == '/news/today') return news;
  if (path == '/news/days') {
    return {
      'days': [
        {'day': '2026-12-07', 'count': 1}
      ]
    };
  }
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
  if (path == '/sectors/today') {
    return {
      'day': '2026-12-04',
      'sectors': [
        {'sector': 'Communication Services', 'n': 8, 's': -0.4, 'badge': 'negative', 'most_positive': 'GOOGL', 'most_negative': 'CMCSA'},
        {'sector': 'Utilities', 'n': 0, 's': null, 'badge': 'no_news', 'most_positive': null, 'most_negative': null},
        for (final name in sector_names.where((n) => n != 'Communication Services' && n != 'Utilities'))
          {'sector': name, 'n': 1, 's': 0.2, 'badge': 'positive', 'most_positive': 'NVDA', 'most_negative': 'AMD'},
      ],
      'most_covered': [
        {'ticker': 'NVDA', 's': -0.07, 'n': 12}
      ],
    };
  }
  if (path == '/stocks/live-sentiment') {
    return {
      'items': [
        {'ticker': 'NVDA', 's_live': -0.4, 'n_live': 2, 'badge': 'negative'}
      ]
    };
  }
  if (RegExp(r'^/stocks/[A-Z]+$').hasMatch(path)) {
    return {
      'ticker': 'NVDA',
      'name': 'NVIDIA Corp.',
      'sector': 'Information Technology',
      'price': {'day': '2026-12-04', 'close': 138.81, 'change': -0.078},
      'sentiment': {'day': '2026-12-04', 's': -0.07, 'n': 1, 'badge': 'neutral', 'few_news': true},
      'volatility': {'as_of_day': '2026-12-04', 'sigma_1': 0.048, 'level': 'high'},
    };
  }
  if (path.endsWith('/range')) {
    return {
      'as_of_day': '2026-12-04', 'p0_day': '2026-12-03', 'p0': 150.57, 'h': int.parse(query['h']!), 'level': 0.8,
      'kappa': 1.39, 'low': 131.28, 'high': 172.7, 'low_accuracy': false,
    };
  }
  if (path.endsWith('/prices')) {
    return {
      'prices': [
        {'day': '2026-12-03', 'close': 150.57},
        {'day': '2026-12-04', 'close': 138.81}
      ]
    };
  }
  if (path.endsWith('/sentiment')) {
    return {
      'series': [
        {'day': '2026-12-03', 's': -0.05, 'n': 4},
        {'day': '2026-12-04', 's': 0.2, 'n': 2}
      ]
    };
  }
  if (path.endsWith('/volatility')) {
    return {
      'series': [
        {'day': '2026-12-03', 'sigma': 0.03},
        {'day': '2026-12-04', 'sigma': 0.05}
      ]
    };
  }
  if (path == '/stoploss') {
    return {
      'entry_price': 150.57,
      'profiles': [
        {'profile': 'moderate', 'distance': 0.2142, 'stop_price': 118.31, 'hit_prob_1m': 0.25}
      ]
    };
  }
  throw StateError('tidak di-mock: $path');
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  draft_tests();
  testWidgets('selagi memuat tampil kerangka, bukan lingkaran berputar', (tester) async {
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks'));
    expect(find.byType(Skeleton), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await settle(tester);
    expect(find.byType(Skeleton), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });
  testWidgets('detail saham: grafik di kiri, panel bertab di kanan', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
    await settle(tester);
    expect(tester.getTopLeft(find.text('Stop-loss')).dx, greaterThan(tester.getTopRight(find.byType(IntradayChart)).dx));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });
  testWidgets('HP: tombol cari di judul hilang selama dialog cari terbuka', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/learn'));
    await settle(tester);
    final button = find.byTooltip('Search stocks');
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await settle(tester);
    expect(tester.widget<Visibility>(find.ancestor(of: button, matching: find.byType(Visibility)).first).visible, isFalse);
    // ketuk di luar dialog untuk menutup
    await tester.tapAt(const Offset(10, 780));
    await settle(tester);
    expect(button.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });
  testWidgets('HP: tanpa bar atas, cari di samping judul, bar bawah ikon saja', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final route in ['/', '/stocks', '/stocks/NVDA', '/learn']) {
      await tester.pumpWidget(VoltyApp(initial_route: route));
      await settle(tester);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byTooltip('Search stocks'), findsOneWidget);
      expect(find.byType(BackButton), route == '/stocks/NVDA' ? findsOneWidget : findsNothing);
      if (route == '/stocks/NVDA') {
        // kembali ada di atas logo, bukan di sebelahnya
        expect(tester.getBottomLeft(find.byType(BackButton)).dy,
            lessThanOrEqualTo(tester.getTopLeft(find.byTooltip('Search stocks')).dy));
      }
      expect(find.byTooltip('Simulator'), route == '/stocks/NVDA' ? findsNothing : findsOneWidget);
      expect(find.text('Simulator'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 60));
    }
  });
  testWidgets('HP: judul Simulator sejajar dengan judul halaman lain', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final corners = <Offset>[];
    for (final (route, title) in [('/sectors', 'Sectors'), ('/simulator', 'Simulator')]) {
      await tester.pumpWidget(VoltyApp(key: ValueKey(route), initial_route: route));
      await settle(tester);
      corners.add(tester.getTopLeft(find.text(title).first));
    }
    expect(corners[1], corners[0]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('menu: tanpa Movers; /news halaman sendiri; tab HP dan isi laci More', (tester) async {
    expect([for (final page in destinations) page.$2],
        ['Home', 'Markets', 'News', 'Sectors', 'Watchlist', 'Simulator', 'Check']);
    expect(search_hits('news', pages: destinations, stocks: const [], news: const []).single.route, '/news');
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/news'));
    await settle(tester);
    expect(find.text('Total portfolio'), findsNothing);
    expect(find.text('Sector sentiment'), findsOneWidget);
    expect(find.text('Market, past month'), findsNothing);
    for (final name in ['Home', 'Markets', 'News', 'Simulator', 'More']) {
      expect(find.byTooltip(name), findsOneWidget);
    }
    expect(find.byTooltip('Watchlist'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    for (final name in ['Sectors', 'Watchlist', 'Check']) {
      expect(find.widgetWithText(ListTile, name), findsOneWidget);
    }
    expect(find.text('Learn'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Movers'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Home'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('/movers membuka Markets dengan tab Markets aktif', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/movers'));
    await settle(tester);
    expect(tester.widget<Shell>(find.byType(Shell)).tab, 1);
    expect(find.text('Total portfolio'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('News: judul sektor tidak bergeser saat sektor dipilih', (tester) async {
    for (final width in [360.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const VoltyApp(initial_route: '/news'));
      await settle(tester);
      final title = find.text('Sector sentiment');
      await Scrollable.ensureVisible(tester.element(title), alignment: 0.3);
      await tester.pump();
      final before = tester.getTopLeft(title).dy;
      final tiles_before = tester.getTopLeft(find.byType(SectorHeatmap)).dy;
      await tester.tap(find.descendant(of: find.byType(SectorHeatmap), matching: find.byType(Tooltip)).first);
      await settle(tester);
      expect(find.textContaining('Show all'), findsOneWidget);
      expect(tester.getTopLeft(title).dy, before);
      // di HP tombol boleh turun ke baris sendiri; di layar lebar petak juga harus diam
      if (width > 700) expect(tester.getTopLeft(find.byType(SectorHeatmap)).dy, tiles_before);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 60));
    }
  });
  test('perbandingan: perubahan sejak hari pertama, hari tanpa harga dikosongkan', () {
    const candles = [Candle('2026-12-02', 1, 1, 1, 100, 0), Candle('2026-12-04', 1, 1, 1, 110, 0)];
    expect(relative_change(['2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04'], candles),
        [null, 0.0, null, closeTo(0.1, 1e-9)]);
  });

  test('perbandingan: hari tanpa berita atau tanpa data dikosongkan', () {
    expect(by_day(['a', 'b', 'c'], [
      {'day': 'a', 's': 0.2, 'n': 3},
      {'day': 'b', 's': 0, 'n': 0},
    ], 's'), [0.2, null, null]);
  });

  testWidgets('perbandingan: pilih maksimal tiga lalu kembali', (tester) async {
    for (final width in [360.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
      await settle(tester);
      await tester.tap(find.text('Compare'));
      await settle(tester);
      for (final name in ['AMD', 'COST']) {
        await tester.tap(find.widgetWithText(ListTile, name));
        await tester.pump();
      }
      expect(find.text('2 of $max_compare selected'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Compare'));
      await settle(tester);
      expect(find.byType(CompareView), findsOneWidget);
      expect(find.text('Stop-loss'), findsNothing);
      expect(find.text('Daily vol.'), findsOneWidget);
      expect(find.text('Daily sentiment, 30 days'), findsOneWidget);
      expect(find.text('Estimated daily volatility, 3M'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Stop comparing'));
      await settle(tester);
      expect(find.byType(CompareView), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 60));
    }
  });
  test('garis kisi grafik jatuh di angka bulat', () {
    expect(nice_ticks(109.63, 225.59), [150, 200]);
    expect(nice_ticks(0, 0.315), [0, 0.2]);
    expect(nice_ticks(5, 5), [5]);
  });
  test('server aset adegan hanya menyajikan file adegan dan aset', () {
    expect(asset_for('/office3d/office.js'), 'web/office3d/office.js');
    expect(asset_for('/assets/assets/logos/NVDA.png'), 'assets/logos/NVDA.png');
    expect(asset_for('/office3d/../pubspec.yaml'), isNull);
    expect(asset_for('/'), isNull);
    expect(asset_for('/AssetManifest.json'), isNull);
  });
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Api.client = MockClient(
        (request) async => http.Response(jsonEncode(respond(request.url.path, request.url.queryParameters)), 200));
  });

  test('ringkasan pasar: rata-rata harga dan sentimen per hari', () {
    final series = average_change([
      Quote('A', [100, 110], ['2026-12-03', '2026-12-04']),
      Quote('B', [50, 45], ['2026-12-03', '2026-12-04']),
    ]);
    expect(series.first, ('2026-12-03', 0.0));
    expect(series.last.$2, closeTo(0, 1e-9));
    expect(
        average_sentiment([
          [
            {'day': '2026-12-04', 's': 0.5, 'n': 3}
          ],
          [
            {'day': '2026-12-04', 's': -0.5, 'n': 1},
            {'day': '2026-12-05', 's': 0, 'n': 0}
          ],
        ]),
        [('2026-12-04', 0.25, 4)]);
  });

  testWidgets('peta sektor: petak mengikuti kekuatan skor, kilau bisa dijeda', (tester) async {
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(
        home: Scaffold(
      body: SectorHeatmap(const [
        {'sector': 'Health Care', 'n': 9, 's': 0.1},
        {'sector': 'Energy', 'n': 1, 's': -0.8},
        {'sector': 'Real Estate', 'n': 0, 's': null},
        {'sector': 'Financials', 'n': 2, 's': 0.4},
        {'sector': 'Utilities', 'n': 2, 's': 0.2},
      ], on_select: (_) {}),
    ))));
    Size tile(String name) => tester.getSize(find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first);
    double area(String name) => tile(name).width * tile(name).height;
    // luas sebanding bobot (0,25 + |skor|); garis 1px memberi sedikit selisih
    expect(area('Energy') / area('Financials'), closeTo(1.05 / 0.65, 0.07));
    expect(area('Financials'), greaterThan(area('Health')));
    // seperti puzzle: tinggi petak tidak hanya satu-dua macam, dan blok terisi penuh setinggi 4 x 68
    final names = ['Energy', 'Financials', 'Utilities', 'Health', 'Real Estate'];
    expect({for (final name in names) tile(name).height.round()}.length, greaterThan(2));
    final boxes = [
      for (final name in names) tester.getRect(find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first)
    ];
    final block = boxes.reduce((a, b) => a.expandToInclude(b));
    expect(block.size, const Size(800, 272));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    motion_paused.value = true;
    addTearDown(() => motion_paused.value = false);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  test('pencarian: halaman, saham, lalu berita', () {
    final stocks = [
      {'ticker': 'BAC', 'name': 'Bank of America', 'sector': 'Financials'},
      {'ticker': 'AMZN', 'name': 'Amazon.com Inc.', 'sector': 'Consumer Discretionary'},
    ];
    List<SearchHit> find_hits(String query) =>
        search_hits(query, pages: destinations, stocks: stocks, news: news['items'] as List);
    expect(find_hits('').map((hit) => hit.group).toSet(), {'Menu'});
    expect(find_hits('movers').single.route, '/stocks');
    final amazon = find_hits('amazon');
    expect(amazon.map((hit) => hit.group), ['Stocks', 'News today']);
    expect(amazon.first.route, '/stocks/AMZN');
    expect(amazon.last.url, 'https://example.com');
  });

  testWidgets('pencarian: ketik lalu pilih halaman dari saran', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'settings');
    await settle(tester);
    await tester.tap(find.text('Open page'));
    await settle(tester);
    expect(find.text('About volty'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  test('format angka dan waktu', () {
    expect(usd(10120.5), r'$10,120.50');
    expect(percent(-0.0001), '0.0%');
    expect(score(-0.84), '−0.84');
    expect(parse_amount('5,000'), 5000);
    expect(parse_amount('185,5'), isNull);
    expect(parse_amount('185.5'), 185.5);
    expect(parse_amount('-1'), isNull);
    expect(parse_amount('abc'), isNull);
    expect(forecast_hour_wib('2026-12-04'), '21:00');
    expect(forecast_hour_wib('2026-06-01'), '20:00');
  });

  test('pesan error backend diterjemahkan', () {
    expect(english_error('saham tidak ditemukan: ZZZ'), 'Stock not found.');
    expect(english_error('something else'), 'something else');
  });

  for (final width in [320.0, 360.0, 800.0, 1000.0, 1280.0, 1600.0]) {
    for (final route in ['/', '/stocks', '/stocks/NVDA', '/sectors', '/movers', '/watchlist', '/simulator', '/check', '/learn', '/settings', '/news', '/practice']) {
      testWidgets('$route tampil tanpa error di lebar $width', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(VoltyApp(initial_route: route));
        await settle(tester);
        expect(tester.takeException(), isNull);
        if (route != '/learn' && route != '/settings') expect(find.textContaining('Not investment advice'), findsNothing);
        expect(find.textContaining('tidak di-mock'), findsNothing);
        expect(find.text('Try again'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 60));
      });
    }
  }

  testWidgets('pindah halaman: pita harga langsung tampil dan harga tidak diambil ulang', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var price_requests = 0;
    Api.client = MockClient((request) async {
      if (request.url.path.endsWith('/prices')) price_requests++;
      return http.Response(jsonEncode(respond(request.url.path, request.url.queryParameters)), 200);
    });
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(price_requests, 3);

    await tester.tap(find.text('Sectors').first);
    await tester.pump();
    // halaman baru boleh memuat; yang tidak boleh berkerangka lagi adalah pita harganya
    expect(find.descendant(of: find.byType(TickerTape), matching: find.byType(Skeleton)), findsNothing);
    await settle(tester);
    expect(price_requests, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('watchlist: bintang menambah saham dan tersimpan', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/watchlist'));
    await settle(tester);
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    await tester.tap(find.byType(WatchStar).first);
    await settle(tester);
    expect(find.text('Your watchlist is empty'), findsNothing);
    expect(Api.watchlist.value, ['NVDA']);
    expect((await SharedPreferences.getInstance()).getStringList('watchlist'), ['NVDA']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('HP: laci More membuka menu yang tidak muat di bar bawah', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    expect(find.byType(GlassSurface), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    expect(find.text('About volty'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('hasil backtest: persentil dan lindung nilai', (tester) async {
    tester.view.physicalSize = const Size(360, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final line = [10000, 10100, 10050];
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(
        theme: volty_theme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SimulationResult({
              'fan': {'p5': line, 'p25': line, 'p50': line, 'p75': line, 'p95': line},
              'metrics': {
                'start_value': 10000, 'median_final': 10050, 'prob_loss': 0.41, 'var_95': 0.11,
                'cvar_95': 0.14, 'median_max_drawdown': 0.05, 'risk_contribution': [1.2, -0.2],
              },
              'actual': {'values': line, 'percentile': 35.2},
            }, const ['NVDA', 'XOM']),
          ),
        ))));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('percentile 35'), findsOneWidget);
    expect(find.textContaining('Hedge'), findsOneWidget);
  });
}

void draft_tests() {
  test('isian dari adegan 3D divalidasi sebelum dipakai', () {
    String json(Object holdings, [int horizon = 21]) =>
        '{"holdings":$holdings,"horizon":$horizon,"backtest":false,"start_date":""}';
    final good = parse_draft(json('[{"ticker":"NVDA","usd":"5000"}]'))!;
    expect(good.holdings, [('NVDA', '5000')]);
    expect(good.start_date, isNull);
    expect(parse_draft('bukan json'), isNull);
    expect(parse_draft(json('[{"ticker":"<img>","usd":"1"}]')), isNull);
    expect(parse_draft(json('[{"ticker":"NVDA","usd":5000}]')), isNull);
    expect(parse_draft(json('[{"ticker":"NVDA","usd":"1"}]', 7)), isNull);
    expect(parse_draft(json('[${List.filled(11, '{"ticker":"NVDA","usd":"1"}').join(',')}]')), isNull);
  });
}
