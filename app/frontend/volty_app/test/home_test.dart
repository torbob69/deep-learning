import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:ui' show Tristate;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wind_kit/wind_kit.dart';
import 'extras_mock.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/features/home.dart' show column_gap, hero_figures_width, panel_body_size, panel_meta_size, panel_primary_size, watchlist_row_height;
import 'package:volty_app/widgets/stock_extras.dart' show EquityCurve;
import 'package:volty_app/widgets/allocation_donut.dart' show Allocation, AllocationDonut;
import 'package:volty_app/widgets/charts.dart' show Chart;
import 'package:volty_app/widgets/common.dart' show Panel;
import 'package:volty_app/widgets/history.dart' show TradeHistory;
import 'package:volty_app/widgets/label_value.dart' show LabelValue;
import 'package:volty_app/widgets/logo.dart' show StockLogo, Tappable;
import 'package:volty_app/widgets/pager.dart' show ReservedRows;
import 'package:volty_app/widgets/order_ticket.dart';
import 'package:volty_app/main.dart';
import 'fake_auth.dart';

Map<String, dynamic> account({bool open = true, List<Map<String, dynamic>>? positions}) => {
      'cash': 99000.0,
      'initial_cash': 100000.0,
      'equity': 100040.0,
      'pnl': 40.0,
      'realized_pnl': 0.0,
      'positions': positions ??
          [
            {'ticker': 'NVDA', 'qty': 10, 'avg_cost': 100.0, 'price': 104.0, 'price_source': 'IEX', 'value': 1040.0, 'unrealized': 40.0}
          ],
      'open_orders': 0,
      'notify': 'ab' * 16,
      'market_open': open,
      'note': 'Virtual money for education.',
    };

Map<String, dynamic> filled = {
  'id': 'o2', 'ticker': 'NVDA', 'side': 'buy', 'type': 'market', 'qty': 5, 'limit_price': null, 'stop_price': null,
  'status': 'filled', 'reason': null, 'fill_price': 104.0, 'fill_bar_ts': '2026-07-17T14:15:00+00:00',
  'created_at': '2026-07-17T14:20:00+00:00',
};

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

// rich: dengan peta sektor dan satu berita, supaya semua kartu Home terisi
void serve(
    {bool open = true,
    List<http.Request>? log,
    List<Map<String, dynamic>>? positions,
    bool rich = false,
    List<Map<String, dynamic>> trades = const [],
    List<Map<String, dynamic>> orders = const []}) {
  Api.client = MockClient((request) async {
    log?.add(request);
    final path = request.url.path;
    final Object body = switch (path) {
      '/stocks' => [
          {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'}
        ],
      '/paper/account' => account(open: open, positions: positions),
      '/paper/orders' when request.method == 'POST' => filled,
      '/paper/orders' => {'orders': orders},
      '/paper/trades' => {'trades': trades},
      '/news/today' => {
          'sentiment_day': '2026-07-17',
          'updated_at': '2026-07-17T10:00:00+00:00',
          'items': [
            if (rich)
              {
                'id': 1, 'title': 'Headline 1', 'url': 'https://example.com', 'source': 'test',
                'published_at': '2026-07-17T02:00:00+00:00', 'label': 'positive', 'score': 0.5, 'tickers': ['NVDA'],
              }
          ],
        },
      '/sectors/today' => {
          'day': '2026-07-17',
          'sectors': [
            if (rich) {'sector': 'Energy', 'n': 3, 's': 0.3, 'badge': 'positive', 'most_positive': 'NVDA', 'most_negative': 'NVDA'},
            if (rich) {'sector': 'Utilities', 'n': 2, 's': -0.2, 'badge': 'negative', 'most_positive': 'NVDA', 'most_negative': 'NVDA'},
          ],
          'most_covered': [],
        },
      '/stocks/NVDA/prices' => {
          'prices': [
            {'day': '2026-07-16', 'close': 100.0},
            {'day': '2026-07-17', 'close': 104.0}
          ]
        },
      '/stocks/NVDA/sentiment' => {'series': []},
      '/stocks/live-prices' => {
          'items': [
            {'ticker': 'NVDA', 'price': 110.0, 'ts': '2026-07-17T15:00:00+00:00', 'session_day': '2026-07-17',
             'prev_close': 100.0, 'stale': false}
          ]
        },
      _ => respond_extras(path) ?? (throw StateError('tidak di-mock: $path')),
    };
    return http.Response(jsonEncode(body), request.method == 'POST' ? 201 : 200);
  });
}

Finder watchlist_tab() => find.descendant(of: find.byType(Panel), matching: find.text('Watchlist'));

Finder portfolio_tab() => find.descendant(of: find.byType(Panel), matching: find.text('Portfolio'));

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Auth.instance = signed_in_auth();
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    Api.watchlist.value = [];
  });

  test('ringkasan order dalam bahasa biasa', () {
    expect(order_summary(filled), 'Bought 5 NVDA at \$104.00 (5-minute bar from 10:15 New York).');
    expect(order_summary({...filled, 'status': 'rejected', 'reason': 'not enough cash'}), 'Rejected: not enough cash.');
    expect(order_summary({...filled, 'status': 'open', 'type': 'limit', 'limit_price': 98.5}),
        'Waiting: buy 5 NVDA, limit \$98.50.');
    expect(order_summary({...filled, 'status': 'cancelled'}), 'Cancelled: buy 5 NVDA.');
  });

  testWidgets('Home: saldo, portofolio, disclaimer, dan nilai mengikuti harga live', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.text('Total portfolio'), findsOneWidget);
    expect(find.text('Active balance \$99,000.00'), findsOneWidget);
    // 99,000 kas + 10 saham x 110 (harga live), bukan 104 dari server
    expect(find.text('\$100,100.00'), findsOneWidget);
    expect(find.textContaining('not investment advice'), findsNothing);
    expect(find.text('Allocation'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Market sentiment'), findsNothing);
    // kas 99,000 dari 100,100
    expect(find.text('98.9%'), findsOneWidget);

    LivePrices.quotes.value = {
      'NVDA': LiveQuote('NVDA', 120.0, DateTime.utc(2026, 7, 17, 15, 5), '2026-07-17', 100.0, false),
    };
    await tester.pump();
    expect(find.text('\$100,200.00'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home: akun baru menampilkan saldo dan ajakan melihat daftar saham', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(positions: []);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.text('Browse stocks'), findsOneWidget);
    expect(find.text('Buy your first stock'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Buy'), findsNothing);
    expect(find.text('Allocation'), findsNothing);
    expect(find.text('Sell'), findsNothing);
    expect(find.text('Active balance \$99,000.00'), findsOneWidget);
    expect(find.text('Sector sentiment'), findsNothing);
    expect(find.textContaining('not investment advice'), findsNothing);
    // "Browse stocks" opens Markets instead of an order ticket
    await tester.tap(find.text('Browse stocks'));
    await settle(tester);
    expect(find.text('All stocks'), findsOneWidget);
    expect(find.byType(OrderTicket), findsNothing);
    await unmount(tester);
  });

  testWidgets('Home: tanpa tombol Buy atau Sell di hero maupun baris posisi', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.widgetWithText(FilledButton, 'Buy'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sell'), findsNothing);
    expect(find.text('Sell'), findsNothing);
    await unmount(tester);
  });

  testWidgets('Home: untung hijau dan rugi merah di baris posisi', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    final arrows = find.descendant(
      of: find.byType(Tappable),
      matching: find.byWidgetPredicate((widget) => widget is Text && ((widget.data ?? '').startsWith('↑') || (widget.data ?? '').startsWith('↓'))),
    );
    expect(arrows, findsWidgets);
    for (final element in arrows.evaluate()) {
      final text = element.widget as Text;
      final expected = text.data!.startsWith('↑') ? gain_text : loss_text;
      expect(text.style?.color ?? DefaultTextStyle.of(element).style.color, expected);
    }
    await unmount(tester);
  });

  testWidgets('hero: label kecil, angka total, lalu saldo aktif kecil, berurutan dari atas', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.text('Home'), findsOneWidget);
    final label = tester.getTopLeft(find.text('Total portfolio')).dy;
    final total = tester.getTopLeft(find.text('\$100,100.00')).dy;
    final balance = tester.getTopLeft(find.text('Active balance \$99,000.00')).dy;
    expect(label, lessThan(total));
    expect(total, lessThan(balance));
    expect(tester.widget<Text>(find.text('\$100,100.00')).style!.fontSize, greaterThan(tester.widget<Text>(find.text('Active balance \$99,000.00')).style!.fontSize!));
    await unmount(tester);
  });

  testWidgets('menu tidak lagi punya Practice; /practice membuka Home', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    expect(destinations.map((page) => page.$2).first, 'Home');
    expect(destinations.map((page) => page.$2), isNot(contains('Practice')));
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/practice'));
    await settle(tester);
    expect(find.text('Practice'), findsNothing);
    expect(find.text('Total portfolio'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home: kartu pratinjau berurutan, dan "See all" membuka halamannya', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(rich: true);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    Finder card(String title) => find.descendant(of: find.byType(Panel), matching: find.text(title));
    Offset at(String title) => tester.getTopLeft(card(title));
    for (final title in ['Markets', 'Sector sentiment', 'Market, past month', 'News sentiment, 30 days', 'Latest news']) {
      expect(card(title), findsOneWidget, reason: title);
    }
    expect(find.text('Your watchlist is empty'), findsNothing);
    expect(card('Top movers'), findsNothing);
    expect(find.text('Market'), findsNothing);
    expect(find.text('Top gainers'), findsOneWidget);
    expect(find.text('Top losers'), findsOneWidget);
    // kolom kiri: Portfolio (dengan tab Watchlist), Markets; kolom kanan sejajar dengan atas Portfolio
    final left = at('Portfolio').dx;
    expect(at('Markets').dx, left);
    expect(at('Watchlist').dy, at('Portfolio').dy);
    expect(at('Portfolio').dy, lessThan(at('Markets').dy));
    final right = at('Sector sentiment').dx;
    expect(right, greaterThan(left + 400));
    final hero_top = tester.getTopLeft(find.text('Total portfolio')).dy;
    expect((at('Sector sentiment').dy - hero_top).abs(), lessThan(40));
    expect(at('Sector sentiment').dy, lessThan(at('Portfolio').dy));
    for (final title in ['Market, past month', 'News sentiment, 30 days', 'Latest news']) {
      expect(at(title).dx, right, reason: title);
    }
    expect(at('Sector sentiment').dy, lessThan(at('Market, past month').dy));
    expect(at('Market, past month').dy, lessThan(at('News sentiment, 30 days').dy));
    expect(at('News sentiment, 30 days').dy, lessThan(at('Latest news').dy));

    await tester.tap(watchlist_tab());
    await settle(tester);
    final links = ['/watchlist', '/stocks', '/sectors', '/news'];
    for (final (index, route) in links.indexed) {
      final link = find.text('See all').at(index);
      await Scrollable.ensureVisible(tester.element(link), alignment: 0.5);
      await tester.pump();
      await tester.tap(link);
      await settle(tester);
      expect(ModalRoute.of(tester.element(find.byType(Shell).last))!.settings.name, route);
      Navigator.of(tester.element(find.byType(Shell).last)).pop();
      await settle(tester);
    }
    await unmount(tester);
  });

  testWidgets('Home akun baru lebar: kolom kanan mulai sejajar hero, tanpa celah di atas Portfolio, tanpa duplikat', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(positions: [], rich: true);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    Finder card(String title) => find.descendant(of: find.byType(Panel), matching: find.text(title));
    for (final title in ['Sector sentiment', 'Market, past month', 'News sentiment, 30 days', 'Latest news']) {
      expect(card(title), findsOneWidget, reason: title);
    }
    final hero_top = tester.getTopLeft(find.text('Total portfolio')).dy;
    expect(tester.getTopLeft(card('Sector sentiment')).dx, greaterThan(tester.getTopLeft(find.text('Total portfolio')).dx + 400));
    expect(tester.getTopLeft(card('Sector sentiment')).dy, lessThan(tester.getTopLeft(card('Portfolio')).dy));
    expect((tester.getTopLeft(card('Sector sentiment')).dy - hero_top).abs(), lessThan(40));
    expect(tester.getTopLeft(card('Market, past month')).dx, tester.getTopLeft(card('Sector sentiment')).dx);
    // the hero no longer takes the height of the heatmap: the portfolio chart follows right after the hero text
    // and Portfolio right after the chart
    final hero_bottom = tester.getBottomLeft(find.text('Prices')).dy;
    expect(tester.getTopLeft(find.byType(EquityCurve)).dy - hero_bottom, lessThan(80));
    expect(tester.getTopLeft(card('Portfolio')).dy - tester.getBottomLeft(find.byType(EquityCurve)).dy, lessThan(80));
    expect(find.text('Browse stocks'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home menggambar grafik nilai portofolio dari /paper/equity', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(rich: true);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.descendant(of: find.byType(EquityCurve), matching: find.byType(Chart)), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home 1600: dua kolom, kolom kanan sejajar dengan hero', (tester) async {
    tester.view.physicalSize = const Size(1600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(rich: true);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    Finder card(String title) => find.descendant(of: find.byType(Panel), matching: find.text(title));
    final hero_top = tester.getTopLeft(find.text('Total portfolio')).dy;
    expect((tester.getTopLeft(card('Sector sentiment')).dy - hero_top).abs(), lessThan(40));
    expect(tester.getTopLeft(card('Sector sentiment')).dx, greaterThan(tester.getTopLeft(card('Markets')).dx + 500));
    await unmount(tester);
  });

  for (final width in [1920.0, 1280.0, 390.0]) {
    testWidgets('Home $width: tab, judul kolom, dan isi Positions/History sejajar di tepi yang sama', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now().toUtc();
      serve(trades: [
        {'ticker': 'NVDA', 'side': 'buy', 'qty': 10, 'price': 100.0, 'bar_ts': now.toIso8601String(),
         'realized_pnl': null, 'executed_at': now.toIso8601String()}
      ], orders: [
        {...filled, 'id': 'o3', 'status': 'rejected', 'reason': 'not enough cash', 'created_at': now.toIso8601String()}
      ]);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      final left = tester.getTopLeft(find.descendant(of: find.byType(Panel), matching: find.text('Portfolio'))).dx;
      expect(find.text('Recent trades'), findsNothing);
      final positions_tab = find.text('Positions');
      expect(tester.getTopLeft(positions_tab).dx, closeTo(left, 0.5));
      final logo = find.descendant(of: find.byType(Panel), matching: find.byType(StockLogo)).first;
      expect(tester.getTopLeft(logo).dx, closeTo(left, 0.5));
      if (width >= 1900) {
        expect(tester.getTopLeft(find.text('Stock')).dx, closeTo(left, 0.5));
        expect(tester.getTopRight(find.text('Value')).dx, closeTo(tester.getTopRight(find.text('\$1,100.00').last).dx, 0.5));
      }
      await tester.tap(find.text('History'));
      await settle(tester);
      expect(find.text('Today'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Today')).dx, closeTo(left, 0.5));
      final history_logo = find.descendant(of: find.byType(TradeHistory), matching: find.byType(StockLogo)).first;
      expect(tester.getTopLeft(history_logo).dx, closeTo(left, 0.5));
      expect(find.textContaining('Rejected: buy 5 NVDA, not enough cash', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  testWidgets('Home di HP 320: semua kartu dalam satu kolom tanpa overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(rich: true);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final markets = find.descendant(of: find.byType(Panel), matching: find.text('Markets'));
    expect(find.descendant(of: find.byType(Panel), matching: find.text('Watchlist')), findsOneWidget);
    final order = ['Portfolio', 'Markets', 'Sector sentiment', 'Market, past month', 'News sentiment, 30 days', 'Latest news'];
    var previous = -1.0;
    for (final title in order) {
      final title_finder = find.descendant(of: find.byType(Panel), matching: find.text(title));
      expect(title_finder, findsOneWidget, reason: title);
      expect(tester.getTopLeft(title_finder).dx, tester.getTopLeft(markets).dx, reason: title);
      final top = tester.getTopLeft(title_finder).dy;
      expect(top, greaterThan(previous), reason: title);
      previous = top;
    }
    await unmount(tester);
  });

  testWidgets('Home di HP 320: tanpa overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('Watchlist'), findsOneWidget);
    expect(find.byTooltip('Search stocks'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sell'), findsNothing);
    await unmount(tester);
  });

  testWidgets('tiket order: kirim order dengan header client dan tampilkan harga isi', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = <http.Request>[];
    serve(log: log);
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA'))))));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('type-market')));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '1'), '5');
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Confirm'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    final post = log.firstWhere((request) => request.method == 'POST');
    expect(jsonDecode(post.body), {'ticker': 'NVDA', 'side': 'buy', 'type': 'market', 'qty': 5});
    expect(post.headers['X-Client-Id'], Api.client_id);
    expect(find.textContaining('Bought 5 NVDA at \$104.00 (5-minute bar from 10:15 New York)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('tiket order: harga wajib untuk limit/stop, jumlah harus bulat, dan pasar tutup tetap bisa order', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = <http.Request>[];
    serve(log: log);
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA'))))));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('type-limit')));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.textContaining('Enter a limit price'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '1'), '2.5');
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.textContaining('whole number'), findsOneWidget);
    expect(log.where((request) => request.method == 'POST'), isEmpty);
    await unmount(tester);

    serve(open: false);
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA'))))));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('type-market')));
    await settle(tester);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    expect(find.textContaining('Fills at the next open'), findsOneWidget);
    await unmount(tester);
  });


  for (final width in [1920.0, 1440.0, 1280.0, 1100.0, 1000.0, 900.0]) {
    testWidgets('Home $width: allocation sits on the right of the hero with a small gap to the figures', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      serve(rich: true);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      final figures_left = tester.getTopLeft(find.text('Total portfolio')).dx;
      final status_bottom = tester.getRect(find.byType(LabelValue)).bottom;
      final figures_top = tester.getTopLeft(find.text('Total portfolio')).dy;
      final allocation = tester.getRect(find.byType(Allocation));
      final donut = tester.getRect(find.byType(AllocationDonut));
      final column = tester.getRect(find.ancestor(of: find.text('Markets'), matching: find.byType(Panel)));
      final gap = allocation.left - (figures_left + hero_figures_width);
      expect(gap, inInclusiveRange(16, 56), reason: 'gap between figures and allocation');
      expect(donut.left, allocation.left);
      expect(donut.width, inInclusiveRange(150, 220));
      expect(allocation.right, lessThanOrEqualTo(column.right + 0.5));
      if (width >= 1280) {
        expect(allocation.right, closeTo(column.right, 0.5), reason: 'allocation is right aligned in the left column');
      }
      final figures_middle = (figures_top + status_bottom) / 2;
      expect((allocation.center.dy - figures_middle).abs(), lessThan(12), reason: 'vertically centred to each other');
      await unmount(tester);
    });
  }

  for (final width in [1920.0, 1280.0]) {
    testWidgets('Home $width: two columns keep 3:2 with a $column_gap px gap', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      serve(rich: true);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await settle(tester);
      Rect panel(String title) => tester.getRect(find.ancestor(of: find.text(title), matching: find.byType(Panel)));
      final left = panel('Markets');
      final right = panel('Sector sentiment');
      expect(right.left - left.right, column_gap);
      expect(left.width / right.width, closeTo(1.5, 0.02));
      await unmount(tester);
    });
  }

  for (final width in [390.0, 320.0]) {
    testWidgets('Home $width: hero stacks the allocation under the figures', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      serve();
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(find.byType(Allocation)).dy, greaterThan(tester.getRect(find.byType(LabelValue)).bottom));
      expect(tester.getTopLeft(find.byType(Allocation)).dx, tester.getTopLeft(find.text('Total portfolio')).dx);
      await unmount(tester);
    });
  }

  group('Portfolio and Watchlist tabs', () {
    Future<void> open_home(WidgetTester tester, {double width = 1280, List<String> watched = const ['NVDA'], bool history = false}) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now().toUtc();
      Api.watchlist.value = watched;
      serve(
        rich: true,
        trades: [
          if (history)
            {'ticker': 'NVDA', 'side': 'buy', 'qty': 10, 'price': 100.0, 'bar_ts': now.toIso8601String(),
             'realized_pnl': null, 'executed_at': now.toIso8601String()}
        ],
      );
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await settle(tester);
    }

    Finder row_text(String text) => find.descendant(of: find.byType(Panel), matching: find.text(text));

    testWidgets('there is no separate Watchlist card, the tab replaces it', (tester) async {
      await open_home(tester, history: true);
      expect(find.byType(Panel).evaluate().where((element) {
        final panel = element.widget as Panel;
        return panel.title == 'Watchlist';
      }), isEmpty);
      expect(portfolio_tab(), findsOneWidget);
      expect(watchlist_tab(), findsOneWidget);
      expect(find.text('Positions'), findsOneWidget);
      expect(find.byType(StockLogo), findsWidgets);
      await unmount(tester);
    });

    testWidgets('the Watchlist tab shows logo, ticker, name, price, change and a star, and links to the page', (tester) async {
      await open_home(tester);
      await tester.tap(watchlist_tab());
      await settle(tester);
      expect(find.text('Positions'), findsNothing);
      expect(row_text('NVDA'), findsWidgets);
      expect(row_text('NVIDIA Corp.'), findsWidgets);
      expect(row_text('\$110.00'), findsWidgets);
      expect(row_text('↑ 10.00%'), findsWidgets);
      expect(find.byTooltip('Remove NVDA from watchlist'), findsOneWidget);
      expect(find.text('See all'), findsWidgets);
      await unmount(tester);
    });

    testWidgets('the Watchlist tab empty state offers Browse all stocks', (tester) async {
      await open_home(tester, watched: const []);
      await tester.tap(watchlist_tab());
      await settle(tester);
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      await tester.tap(find.text('Browse all stocks'));
      await settle(tester);
      expect(find.text('All stocks'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the selected tabs are kept across live updates, other pages and a reload', (tester) async {
      await open_home(tester, history: true);
      await tester.tap(find.text('History'));
      await settle(tester);
      expect(find.text('Today'), findsOneWidget);
      await tester.tap(watchlist_tab());
      await settle(tester);
      expect(find.text('Today'), findsNothing);
      LivePrices.quotes.value = {
        'NVDA': LiveQuote('NVDA', 120.0, DateTime.utc(2026, 7, 17, 15, 5), '2026-07-17', 100.0, false),
      };
      await tester.pump();
      await settle(tester);
      expect(row_text('\$120.00'), findsWidgets);
      expect(find.text('Positions'), findsNothing);
      Auth.instance.user.value = const AuthUser(id: 'u2', email: 'budi@example.com', name: 'Budi', picture: null);
      await settle(tester);
      expect(find.text('Positions'), findsNothing);
      expect(row_text('\$120.00'), findsWidgets);
      await tester.tap(portfolio_tab());
      await settle(tester);
      expect(find.text('Today'), findsOneWidget, reason: 'the sub-tab chosen before is still History');
      await unmount(tester);
    });

    testWidgets('the Watchlist list area is five rows high with one row and when empty', (tester) async {
      await open_home(tester);
      await tester.tap(watchlist_tab());
      await settle(tester);
      expect(tester.getSize(find.byType(ReservedRows)).height, 5 * watchlist_row_height);
      Api.watchlist.value = const [];
      await settle(tester);
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      expect(tester.getSize(find.byType(ReservedRows)).height, 5 * watchlist_row_height);
      await unmount(tester);
    });

    testWidgets('tabs expose button and selected semantics and can take keyboard focus', (tester) async {
      final handle = tester.ensureSemantics();
      await open_home(tester);
      Tristate selected(Finder tab) => tester.getSemantics(find.ancestor(of: tab, matching: find.byType(Tappable)).first).flagsCollection.isSelected;
      expect(selected(portfolio_tab()), Tristate.isTrue);
      expect(selected(watchlist_tab()), Tristate.isFalse);
      final tappable = find.ancestor(of: watchlist_tab(), matching: find.byType(Tappable)).first;
      final inkwell = tester.widget<InkWell>(find.descendant(of: tappable, matching: find.byType(InkWell)));
      expect(inkwell.onTap, isNotNull);
      expect(inkwell.canRequestFocus, isTrue);
      expect(tester.getSemantics(tappable).flagsCollection.isButton, isTrue);
      await tester.tap(watchlist_tab());
      await settle(tester);
      expect(selected(watchlist_tab()), Tristate.isTrue);
      expect(selected(portfolio_tab()), Tristate.isFalse);
      handle.dispose();
      await unmount(tester);
    });

    for (final width in [1920.0, 1280.0, 1160.0, 900.0, 390.0, 320.0]) {
      testWidgets('both tabs fit at $width px without overflow', (tester) async {
        await open_home(tester, width: width, history: true);
        expect(tester.takeException(), isNull);
        for (final sub in ['History', 'Positions']) {
          await tester.tap(find.text(sub));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: sub);
        }
        await tester.tap(watchlist_tab());
        await settle(tester);
        expect(tester.takeException(), isNull);
        Api.watchlist.value = const [];
        await settle(tester);
        expect(find.text('Your watchlist is empty'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }

    testWidgets('Portfolio panel text is larger than the type tokens, the tokens themselves are unchanged', (tester) async {
      await open_home(tester, history: true);
      double size_of(Finder text) =>
          tester.widget<RichText>(find.descendant(of: text.first, matching: find.byType(RichText)).first).text.style!.fontSize!;
      expect(size_of(portfolio_tab()), panel_primary_size);
      expect(size_of(find.text('Positions')), panel_body_size);
      expect(size_of(row_text('NVDA')), panel_body_size);
      expect(find.text('10 shares at \$100.00 avg'), findsOneWidget);
      expect(size_of(find.text('10 shares at \$100.00 avg')), panel_meta_size);
      expect(panel_primary_size, greaterThan(panel_body_size));
      expect(panel_body_size, greaterThan(size_body));
      expect(panel_meta_size, greaterThan(size_meta));
      expect([size_meta, size_body, size_heading, size_title, size_hero], [13.0, 15.0, 17.0, 22.0, 28.0]);
      await unmount(tester);
    });
  });
}
