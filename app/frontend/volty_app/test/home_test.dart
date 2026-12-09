import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/data/paper.dart';
import 'package:volty_app/widgets/order_ticket.dart';
import 'package:volty_app/main.dart';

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

void serve({bool open = true, List<http.Request>? log, List<Map<String, dynamic>>? positions}) {
  Api.client = MockClient((request) async {
    log?.add(request);
    final path = request.url.path;
    final Object body = switch (path) {
      '/stocks' => [
          {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'}
        ],
      '/paper/account' => account(open: open, positions: positions),
      '/paper/orders' when request.method == 'POST' => filled,
      '/paper/orders' => {'orders': []},
      '/paper/trades' => {'trades': []},
      '/news/today' => {'sentiment_day': '2026-07-17', 'updated_at': '2026-07-17T10:00:00+00:00', 'items': []},
      '/sectors/today' => {'day': '2026-07-17', 'sectors': [], 'most_covered': []},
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
      _ => throw StateError('tidak di-mock: $path'),
    };
    return http.Response(jsonEncode(body), request.method == 'POST' ? 201 : 200);
  });
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
  });

  test('ringkasan order dalam bahasa biasa', () {
    expect(order_summary(filled), 'Bought 5 NVDA at \$104.00 (5-minute bar from 10:15 New York).');
    expect(order_summary({...filled, 'status': 'rejected', 'reason': 'not enough cash'}), 'Rejected: not enough cash.');
    expect(order_summary({...filled, 'status': 'open', 'type': 'limit', 'limit_price': 98.5}),
        'Waiting: buy 5 NVDA, limit \$98.50.');
    expect(order_summary({...filled, 'status': 'cancelled'}), 'Cancelled: buy 5 NVDA.');
  });

  test('posisi ke simulator: terbesar dulu, paling banyak 10, harga live bila ada', () {
    final positions = [
      for (var i = 0; i < 12; i++) {'ticker': 'T${i.toString().padLeft(2, '0')}', 'qty': 1 + i, 'price': 10.0},
    ];
    final rows = Paper.simulator_holdings(positions);
    expect(rows, hasLength(10));
    expect(rows.first, ('T11', 120.0));
    expect(rows.last, ('T02', 30.0));
    expect(Paper.simulator_holdings(positions, prices: {'T00': 1000.0}).first, ('T00', 1000.0));
  });

  testWidgets('Home: saldo, portofolio, disclaimer, dan nilai mengikuti harga live', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.text('Total portfolio value'), findsOneWidget);
    expect(find.text('Active balance'), findsOneWidget);
    expect(find.text('\$99,000.00'), findsOneWidget);
    // 99,000 kas + 10 saham x 110 (harga live), bukan 104 dari server
    expect(find.text('\$100,100.00'), findsOneWidget);
    expect(find.textContaining('not investment advice'), findsWidgets);
    expect(find.text('Simulate these positions'), findsOneWidget);
    expect(find.text('Allocation'), findsOneWidget);
    // kas 99,000 dari 100,100
    expect(find.text('98.9%'), findsOneWidget);

    LivePrices.quotes.value = {
      'NVDA': LiveQuote('NVDA', 120.0, DateTime.utc(2026, 7, 17, 15, 5), '2026-07-17', 100.0, false),
    };
    await tester.pump();
    expect(find.text('\$100,200.00'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home: akun baru menampilkan saldo dan ajakan beli pertama', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve(positions: []);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(find.text('Buy your first stock'), findsOneWidget);
    expect(find.text('Allocation'), findsNothing);
    expect(find.text('Sell'), findsNothing);
    expect(find.text('\$99,000.00'), findsWidgets);
    expect(find.textContaining('not investment advice'), findsWidgets);
    await tester.tap(find.text('Buy your first stock'));
    await settle(tester);
    expect(find.text('New order'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home: Buy membuka tiket dengan pemilih saham, Sell di posisi mengisi saham dan jumlah', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Buy'));
    await settle(tester);
    expect(find.text('New order'), findsOneWidget);
    expect(find.byType(OrderTicket), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.byType(OrderTicket), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Sell'));
    await settle(tester);
    expect(find.text('Order NVDA'), findsOneWidget);
    // jumlah awal adalah seluruh posisi
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sell NVDA'), findsOneWidget);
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
    expect(find.text('Total portfolio value'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Home di HP 320: tanpa overflow, tombol Buy dan Sell dari posisi tetap terjangkau', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    serve();
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('News'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Buy'));
    await settle(tester);
    expect(find.text('New order'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('tiket order: kirim order dengan header client dan tampilkan harga isi', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = <http.Request>[];
    serve(log: log);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA')))));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '1'), '5');
    await tester.tap(find.text('Buy NVDA'));
    await settle(tester);
    final post = log.firstWhere((request) => request.method == 'POST');
    expect(jsonDecode(post.body), {'ticker': 'NVDA', 'side': 'buy', 'type': 'market', 'qty': 5});
    expect(post.headers['X-Client-Id'], Api.client_id);
    expect(find.textContaining('Bought 5 NVDA at \$104.00 (5-minute bar from 10:15 New York)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('tiket order: harga wajib untuk limit/stop, jumlah harus bulat, dan pasar tutup menonaktifkan tombol', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = <http.Request>[];
    serve(log: log);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA')))));
    await settle(tester);
    await tester.tap(find.text('Limit'));
    await tester.pump();
    await tester.tap(find.text('Buy NVDA'));
    await settle(tester);
    expect(find.textContaining('Enter a limit price'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '1'), '2.5');
    await tester.tap(find.text('Buy NVDA'));
    await settle(tester);
    expect(find.textContaining('whole number'), findsOneWidget);
    expect(log.where((request) => request.method == 'POST'), isEmpty);
    await unmount(tester);

    serve(open: false);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA')))));
    await settle(tester);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(find.textContaining('Orders open 09:30 to 16:00 New York'), findsOneWidget);
    await unmount(tester);
  });
}
