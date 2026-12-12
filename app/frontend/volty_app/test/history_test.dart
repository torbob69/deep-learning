import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/history.dart';

import 'wind_app.dart';

// 10 Dec 2026 15:00 UTC = 10:00 New York (EST) = 22:00 WIB
final now = DateTime.utc(2026, 12, 10, 15);

Map<String, dynamic> trade(
  String side,
  DateTime when, {
  String ticker = 'NVDA',
  int qty = 5,
  double price = 104,
  double? realized,
}) => {
  'ticker': ticker,
  'side': side,
  'qty': qty,
  'price': price,
  'bar_ts': when.toIso8601String(),
  'realized_pnl': realized,
  'executed_at': when.toIso8601String(),
};

Map<String, dynamic> order(String status, DateTime when, {String? reason}) => {
  'id': 'o-$status',
  'ticker': 'TSLA',
  'side': 'buy',
  'type': 'market',
  'qty': 400,
  'limit_price': null,
  'stop_price': null,
  'status': status,
  'reason': reason,
  'fill_price': null,
  'fill_bar_ts': null,
  'created_at': when.toIso8601String(),
};

final trades = [
  trade('sell', DateTime.utc(2026, 12, 10, 14, 40), realized: -41),
  trade('sell', DateTime.utc(2026, 12, 10, 14, 35), ticker: 'AAPL', qty: 3, price: 228.1, realized: 84.3),
  trade('buy', DateTime.utc(2026, 12, 9, 15, 0), ticker: 'AAPL', qty: 15, price: 200),
  trade('buy', DateTime.utc(2026, 12, 1, 15, 0), qty: 50, price: 180.5),
  trade('buy', DateTime.utc(2026, 11, 20, 15, 0), qty: 1),
];

final orders = [
  order('rejected', DateTime.utc(2026, 12, 10, 14, 50), reason: 'not enough cash'),
  order('cancelled', DateTime.utc(2026, 12, 9, 16, 0)),
  order('open', DateTime.utc(2026, 12, 10, 14, 55)),
  order('filled', DateTime.utc(2026, 12, 10, 14, 56)),
];

Future<void> show(WidgetTester tester, Widget child, {double width = 800}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    wind_app(
      home: Scaffold(
        body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Color? color_of(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style?.color;

void main() {
  setUp(() => Api.directory.clear());

  test('dikelompokkan per hari New York, terbaru dulu, order terisi dan menunggu tidak ikut', () {
    final groups = history_groups(trades, orders);
    expect([for (final group in groups) group.$1], ['2026-12-10', '2026-12-09']);
    expect([for (final group in history_groups(trades, orders, page: 1)) group.$1], ['2026-12-01', '2026-11-20']);
    expect([for (final entry in groups.first.$2) entry.is_trade], [false, true, true]);
    expect(groups[1].$2.length, 2);
    // 01:00 UTC is still the previous evening in New York
    expect(history_groups([trade('buy', DateTime.utc(2026, 12, 10, 1))], const []).first.$1, '2026-12-09');
  });

  test('judul hari: Today, Yesterday, lalu tanggal; tahun hanya kalau bukan tahun ini', () {
    expect(history_day_label('2026-12-10', now), 'Today');
    expect(history_day_label('2026-12-09', now), 'Yesterday');
    expect(history_day_label('2026-12-01', now), 'Tue, 1 Dec');
    expect(history_day_label('2025-12-01', now), 'Mon, 1 Dec 2025');
  });

  test('ringkasan dan laba terealisasi hanya untuk bulan ini', () {
    expect(history_summary(trades, now), '4 trades this month: 2 buys, 2 sells');
    expect(history_realized(trades, now), closeTo(43.3, 1e-9));
    expect(history_summary([trades.last], now), isNull);
    expect(history_realized([trades.last], now), isNull);
  });

  test('jam ditampilkan di New York dan WIB', () {
    expect(history_clock(DateTime.utc(2026, 12, 10, 14, 40)), '09:40\u00a0NY,\u00a021:40\u00a0WIB');
  });

  testWidgets('baris jual memakai panah, tanda, dan warna untung/rugi; beli tanpa laba', (tester) async {
    var page = 0;
    await show(
      tester,
      StatefulBuilder(
        builder: (context, set_state) =>
            TradeHistory(trades: trades, orders: orders, now: now, page: page, on_page: (value) => set_state(() => page = value)),
      ),
    );
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Tue, 1 Dec'), findsNothing);
    expect(find.text('↓ −\$41.00'), findsOneWidget);
    expect(color_of(tester, '↓ −\$41.00'), loss_text);
    expect(find.text('↑ +\$84.30'), findsOneWidget);
    expect(color_of(tester, '↑ +\$84.30'), gain_text);
    expect(find.text('\$520.00'), findsOneWidget);
    expect(find.textContaining('Rejected: buy 400 TSLA, not enough cash'), findsOneWidget);
    expect(find.textContaining('Cancelled: buy 400 TSLA'), findsOneWidget);
    expect(find.textContaining('Waiting'), findsNothing);
    expect(find.textContaining('4 trades this month', findRichText: true), findsOneWidget);
    expect(find.textContaining('↑ +\$43.30', findRichText: true), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((widget) => widget is Tooltip && widget.message == 'Next page'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tue, 1 Dec'), findsOneWidget);
    expect(find.text('Today'), findsNothing);
    expect(find.textContaining('4 trades this month', findRichText: true), findsOneWidget);
  });

  testWidgets('kosong: satu kalimat yang menjelaskan', (tester) async {
    await show(tester, const TradeHistory(trades: [], orders: []));
    expect(find.text('No trades yet. Your filled orders will appear here.'), findsOneWidget);
  });

  testWidgets('selagi dimuat: kerangka, bukan teks', (tester) async {
    await show(tester, const TradeHistory(trades: null));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });

  testWidgets('mengetuk baris membuka halaman saham', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? opened;
    await tester.pumpWidget(
      wind_app(
        home: Builder(
          builder: (context) => Navigator(
            onGenerateRoute: (settings) {
              if (settings.name != '/') opened = settings.name;
              return MaterialPageRoute(
                builder: (_) => Scaffold(
                  body: TradeHistory(trades: [trades.first], now: now),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('Sold 5\u00a0×', findRichText: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened, '/stocks/NVDA');
  });

  testWidgets('tidak meluap di layar 320 px, juga dengan nama perusahaan panjang', (tester) async {
    Api.directory['NVDA'] = {'ticker': 'NVDA', 'name': 'NVIDIA Corporation with a very long legal company name'};
    final big = [trade('sell', DateTime.utc(2026, 12, 10, 14), qty: 12345, price: 1234.56, realized: -123456.78), ...trades];
    await show(tester, TradeHistory(trades: big, orders: orders, now: now), width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kurangi gerak: langsung terlihat tanpa memudar', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wind_app(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: TradeHistory(trades: trades, now: now),
          ),
        ),
      ),
    );
    final opacity = tester.widget<Opacity>(find.ancestor(of: find.text('Today'), matching: find.byType(Opacity)).first);
    expect(opacity.opacity, 1);
  });
}
