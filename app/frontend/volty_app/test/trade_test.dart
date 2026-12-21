import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/main.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/common.dart' show TextTab;

import 'chart_test.dart' as chart;
import 'fake_auth.dart';

Map<String, dynamic> nvda_position({int qty = 10}) =>
    {'ticker': 'NVDA', 'qty': qty, 'avg_cost': 100.0, 'price': 104.0, 'price_source': 'IEX', 'value': 104.0 * qty, 'unrealized': 4.0 * qty};

Map<String, dynamic> stop_order() => {
      'id': 'o1', 'ticker': 'NVDA', 'side': 'sell', 'type': 'stop', 'qty': 10, 'limit_price': null, 'stop_price': 95.0,
      'status': 'open', 'reason': null, 'fill_price': null, 'fill_bar_ts': null, 'created_at': '2026-07-17T14:00:00+00:00',
    };

var positions = <Map<String, dynamic>>[];
var orders = <Map<String, dynamic>>[];
var market_open = true;
final log = <http.Request>[];

void serve({List<Map<String, dynamic>>? held, List<Map<String, dynamic>>? waiting, bool open = true}) {
  positions = held ?? [];
  orders = waiting ?? [];
  market_open = open;
  log.clear();
  Api.client = MockClient((request) async {
    log.add(request);
    final path = request.url.path;
    final Object body;
    if (path == '/paper/account') {
      body = {
        'cash': 99000.0, 'initial_cash': 100000.0, 'equity': 100040.0, 'pnl': 40.0, 'realized_pnl': 0.0,
        'positions': positions, 'open_orders': orders.length, 'notify': 'ab' * 16, 'market_open': market_open,
        'note': 'Virtual money for education.',
      };
    } else if (path == '/paper/orders' && request.method == 'POST') {
      final sent = jsonDecode(request.body) as Map<String, dynamic>;
      final waits = sent['type'] != 'market';
      body = {
        'id': 'o2', 'ticker': sent['ticker'], 'side': sent['side'], 'type': sent['type'], 'qty': sent['qty'],
        'limit_price': sent['limit_price'], 'stop_price': sent['stop_price'], 'status': waits ? 'open' : 'filled',
        'reason': null, 'fill_price': waits ? null : 104.0, 'fill_bar_ts': waits ? null : '2026-07-17T14:15:00+00:00',
        'created_at': '2026-07-17T14:20:00+00:00',
      };
    } else if (path == '/paper/orders') {
      body = {'orders': orders};
    } else if (path == '/paper/orders/o1/cancel') {
      orders = [];
      body = {};
    } else if (path == '/paper/trades') {
      body = {'trades': []};
    } else {
      body = chart.respond(request.url);
    }
    return http.Response(jsonEncode(body), request.method == 'POST' ? 201 : 200);
  });
}

Future<void> open_stock(WidgetTester tester, Size size) async {
  chart.screen(tester, size);
  await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/NVDA'));
  await chart.settle(tester);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pump();
  }
  await tester.tap(finder);
  await chart.settle(tester);
}

final buy_button = find.widgetWithText(FilledButton, 'Buy');
final sell_button = find.widgetWithText(FilledButton, 'Sell');

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Auth.instance = signed_in_auth();
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    serve();
  });

  testWidgets('HP: bar Buy/Sell menggantikan bar navigasi; Sell nonaktif tanpa saham, dengan keterangan', (tester) async {
    await open_stock(tester, const Size(390, 800));
    expect(buy_button, findsOneWidget);
    expect(tester.widget<FilledButton>(sell_button).onPressed, isNull);
    expect(find.textContaining('nothing to sell'), findsOneWidget);
    expect(find.text('Your position'), findsNothing);
    expect(find.byTooltip('Home'), findsNothing);
    expect(find.byTooltip('More'), findsNothing);
    expect(tester.getBottomLeft(buy_button).dy, lessThanOrEqualTo(800));
    expect(tester.getBottomLeft(buy_button).dy, greaterThan(700));

    // tetap terlihat saat halaman digulir
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -600));
    await chart.settle(tester);
    expect(buy_button.hitTestable(), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('layar lebar: Buy dan Sell di judul tanpa menggulir; Sell aktif kalau ada saham', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    expect(buy_button.hitTestable(), findsOneWidget);
    expect(tester.widget<FilledButton>(sell_button.first).onPressed, isNotNull);
    expect(find.textContaining('nothing to sell'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('Buy membuka tiket dengan saham dan sisi terisi; tab Trade tidak ada', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    expect(find.text('Trade'), findsNothing);
    await tap(tester, buy_button);
    expect(find.text('Order NVDA'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    expect(find.text('Available cash'), findsOneWidget);
    expect(find.text('\$99,000.00'), findsOneWidget);
    expect(find.textContaining('Estimated cost'), findsOneWidget);
    // header: harga live terakhir dan jam IEX-nya
    expect(find.text('\$104.00'), findsWidgets);
    expect(find.textContaining('IEX,'), findsWidgets);
    await chart.unmount(tester);
  });

  testWidgets('Sell di bar mengisi sisi jual dan 1 saham; kartu posisi tidak punya Sell atau Sell all', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    expect(find.text('Your position'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sell all'), findsNothing);
    expect(sell_button, findsOneWidget);
    await tap(tester, sell_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    expect(find.text('10 shares'), findsOneWidget);
    expect(find.textContaining('Estimated proceeds'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('Max: beli = kas dibagi harga (dibulatkan ke bawah), jual = seluruh posisi; total perkiraan', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    // harga live 104: 99,000 / 104 = 951,9
    await tap(tester, find.text('Max'));
    expect(find.widgetWithText(TextField, '951'), findsOneWidget);
    expect(find.text('\$98,904.00'), findsOneWidget);

    await tap(tester, find.byTooltip('Fewer shares'));
    expect(find.widgetWithText(TextField, '950'), findsOneWidget);
    await tap(tester, find.byTooltip('More shares'));
    expect(find.widgetWithText(TextField, '951'), findsOneWidget);

    // limit: perkiraan memakai harga isian, Max ikut harga itu
    await tap(tester, find.text('Back'));
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    await tester.enterText(find.byKey(const ValueKey('price')), '99');
    await tester.pump();
    await tap(tester, find.text('Max'));
    expect(find.widgetWithText(TextField, '1000'), findsOneWidget);
    expect(find.text('\$99,000.00'), findsWidgets);

    await tap(tester, find.text('Back'));
    await tap(tester, find.byKey(const ValueKey('side-sell')));
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    await tap(tester, find.text('Max'));
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.text('\$990.00'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('slider saham: warna sisi, geser ke ujung = 1 dan Max; jual dibatasi posisi', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    final slider = find.byKey(const ValueKey('shares-slider'));
    Color? track() => tester.widget<SliderTheme>(find.descendant(of: slider, matching: find.byType(SliderTheme))).data.activeTrackColor;
    expect(track(), gain_text);
    expect(find.text('25%'), findsNothing);

    await Scrollable.ensureVisible(tester.element(slider), alignment: 0.5);
    await tester.pump();
    await tester.drag(slider, const Offset(2000, 0));
    await chart.settle(tester);
    expect(find.widgetWithText(TextField, '951'), findsOneWidget);
    await tester.drag(slider, const Offset(-2000, 0));
    await chart.settle(tester);
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).divisions, isNull);

    await tap(tester, find.text('Back'));
    await tap(tester, find.byKey(const ValueKey('side-sell')));
    await tap(tester, find.byKey(const ValueKey('type-market')));
    expect(track(), loss_text);
    expect(tester.widget<Slider>(find.byType(Slider)).divisions, 9);
    await Scrollable.ensureVisible(tester.element(slider), alignment: 0.5);
    await tester.pump();
    await tester.drag(slider, const Offset(2000, 0));
    await chart.settle(tester);
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.text('\$1,040.00'), findsWidgets);
    await chart.unmount(tester);
  });

  testWidgets('slider nonaktif tanpa harga atau saham; mengetik tetap bisa', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    await tester.enterText(find.byKey(const ValueKey('shares')), '3');
    await tester.pump();
    expect(find.widgetWithText(TextField, '3'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('price')), '99');
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNotNull);
    await chart.unmount(tester);
  });

  testWidgets('nominal: \$1,000 di harga \$104 = 9 saham, body POST tetap qty bulat', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tap(tester, find.byKey(const ValueKey('mode-amount')));
    await tester.enterText(find.byKey(const ValueKey('amount')), '1000');
    await tester.pump();
    expect(find.text('≈ 9'), findsOneWidget);
    expect(find.text('\$936.00'), findsOneWidget);
    expect(find.text('\$64.00'), findsOneWidget);
    await tap(tester, find.text('Next'));
    expect(find.text('Review order'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    await tap(tester, find.text('Confirm'));
    await tester.pump(const Duration(seconds: 6));
    final sent = jsonDecode(log.lastWhere((request) => request.method == 'POST').body);
    expect(sent, {'ticker': 'NVDA', 'side': 'buy', 'type': 'market', 'qty': 9});
    await chart.unmount(tester);
  });

  testWidgets('nominal: kurang dari satu saham diberi pesan dan Next nonaktif; maks dua desimal', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tap(tester, find.byKey(const ValueKey('mode-amount')));
    await tester.enterText(find.byKey(const ValueKey('amount')), '50.5');
    await tester.pump();
    expect(find.text('Amount is less than one share (\$104.00)'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next')).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('amount')), '50.555');
    await tester.pump();
    expect(find.widgetWithText(TextField, '50.5'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('ganti mode membawa nilai: saham ke nominal dan kembali dibulatkan ke bawah', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tester.enterText(find.byKey(const ValueKey('shares')), '5');
    await tester.pump();
    await tap(tester, find.byKey(const ValueKey('mode-amount')));
    expect(find.widgetWithText(TextField, '520'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('amount')), '1000');
    await tester.pump();
    await tap(tester, find.byKey(const ValueKey('mode-shares')));
    expect(find.widgetWithText(TextField, '9'), findsOneWidget);
    expect(find.text('\$936.00'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('nominal limit: tunggu harga limit, lalu konversi memakai harga itu', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    await tap(tester, find.byKey(const ValueKey('mode-amount')));
    await tester.enterText(find.byKey(const ValueKey('amount')), '1000');
    await tester.pump();
    expect(find.text('Enter the limit price first'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next')).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('price')), '250');
    await tester.pump();
    expect(find.text('≈ 4'), findsOneWidget);
    expect(find.text('\$0.00'), findsWidgets);
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Confirm'));
    await tester.pump(const Duration(seconds: 6));
    final sent = jsonDecode(log.lastWhere((request) => request.method == 'POST').body);
    expect(sent, {'ticker': 'NVDA', 'side': 'buy', 'type': 'limit', 'qty': 4, 'limit_price': 250.0});
    await chart.unmount(tester);
  });

  testWidgets('nominal jual: Max = nilai posisi, lebih dari posisi diblokir', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, sell_button.last);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tap(tester, find.byKey(const ValueKey('mode-amount')));
    await tap(tester, find.text('Max'));
    expect(find.widgetWithText(TextField, '1040'), findsOneWidget);
    expect(find.text('≈ 10'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).max, 1040);

    await tester.enterText(find.byKey(const ValueKey('amount')), '2000');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.text('You hold only 10 shares of NVDA.'), findsOneWidget);
    expect(log.where((request) => request.method == 'POST'), isEmpty);
    await chart.unmount(tester);
  });

  testWidgets('tinjau, konfirmasi, lalu sukses; body POST dan header client persis', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tester.enterText(find.byKey(const ValueKey('shares')), '5');
    await tester.pump();
    await tap(tester, find.text('Next'));

    expect(log.where((request) => request.method == 'POST'), isEmpty);
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('\$520.00'), findsOneWidget);
    expect(find.textContaining('virtual money'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);

    await tap(tester, find.text('Back'));
    expect(find.text('Next'), findsOneWidget);
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Confirm'));
    await tester.pump(const Duration(seconds: 6));

    final posts = log.where((request) => request.method == 'POST').toList();
    expect(posts, hasLength(1));
    expect(jsonDecode(posts.single.body), {'ticker': 'NVDA', 'side': 'buy', 'type': 'market', 'qty': 5});
    expect(posts.single.headers['X-Client-Id'], Api.client_id);
    expect(find.text('Bought 5 NVDA at \$104.00 (5-minute bar from 10:15 New York).'), findsOneWidget);
    expect(find.text('View portfolio'), findsOneWidget);

    await tap(tester, find.text('Done'));
    expect(find.text('Order NVDA'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('tombol Close di langkah jumlah kembali ke halaman saham tanpa mengirim order; tidak ada di layar hasil', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    expect(find.text('Available cash'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('Order NVDA'), findsNothing);
    expect(buy_button, findsOneWidget);
    expect(log.where((request) => request.method == 'POST'), isEmpty);

    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Confirm'));
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Done'), findsOneWidget);
    expect(find.byTooltip('Close'), findsNothing);
    await chart.unmount(tester);
  });

  for (final (size, on_left) in [(const Size(390, 900), true), (const Size(1280, 900), false)]) {
    testWidgets('tombol Close ada di ${on_left ? 'kiri' : 'kanan'} pada lebar ${size.width.round()}', (tester) async {
      await open_stock(tester, size);
      await tap(tester, buy_button);
      await tap(tester, find.byKey(const ValueKey('type-market')));
      final center = tester.getCenter(find.byTooltip('Close')).dx;
      expect(center < size.width / 2, on_left);
      await chart.unmount(tester);
    });
  }

  testWidgets('order limit menunggu: pesan "Order placed" dan halaman Portfolio lewat View portfolio', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    await tester.enterText(find.byKey(const ValueKey('price')), '98.5');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.text('Limit at \$98.50'), findsOneWidget);
    await tap(tester, find.text('Confirm'));
    await tester.pump(const Duration(seconds: 6));
    final sent = jsonDecode(log.lastWhere((request) => request.method == 'POST').body);
    expect(sent, {'ticker': 'NVDA', 'side': 'buy', 'type': 'limit', 'qty': 1, 'limit_price': 98.5});
    expect(find.textContaining('Order placed, waiting for \$98.50'), findsOneWidget);

    await tap(tester, find.text('View portfolio'));
    expect(find.text('Order NVDA'), findsNothing);
    expect(find.widgetWithText(TextTab, 'Positions'), findsOneWidget);
    expect(find.textContaining('Total portfolio'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('validasi: melebihi kas atau saham yang dipegang diblokir sebelum dikirim', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tester.enterText(find.byKey(const ValueKey('shares')), '1000');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.textContaining('Not enough cash'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);

    await tap(tester, find.text('Back'));
    await tap(tester, find.byKey(const ValueKey('side-sell')));
    await tap(tester, find.byKey(const ValueKey('type-market')));
    await tester.enterText(find.byKey(const ValueKey('shares')), '11');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.text('You hold only 10 shares of NVDA.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('shares')), '2000000');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.textContaining('whole number from 1 to 1,000,000'), findsOneWidget);

    await tap(tester, find.text('Back'));
    await tap(tester, find.byKey(const ValueKey('type-limit')));
    await tester.enterText(find.byKey(const ValueKey('price')), '10.12345');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('shares')), '1');
    await tester.pump();
    await tap(tester, find.text('Next'));
    expect(find.textContaining('at most 4 decimals'), findsOneWidget);
    expect(log.where((request) => request.method == 'POST'), isEmpty);
    await chart.unmount(tester);
  });

  testWidgets('pasar tutup: Review tetap aktif dan order diantre sampai buka', (tester) async {
    serve(open: false);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    await tap(tester, find.byKey(const ValueKey('type-market')));
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next')).onPressed, isNotNull);
    expect(find.textContaining('Fills at the next open'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('/trade: kartu posisi tampil tanpa tombol Sell dan Sell all', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    await tap(tester, buy_button);
    expect(find.text('Order NVDA'), findsOneWidget);
    expect(find.text('Your position'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sell all'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sell'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('kartu posisi: nilai dan untung rugi mengikuti harga live, warna dari token tema', (tester) async {
    serve(held: [nvda_position()]);
    await open_stock(tester, const Size(1280, 900));
    expect(find.text('Your position'), findsOneWidget);
    expect(find.text('Average cost'), findsOneWidget);
    expect(find.text('\$1,040.00'), findsOneWidget);
    Color? color_of(String text) => tester.widget<Text>(find.text(text)).style?.color;
    expect(color_of('↑ +\$40.00 (4.00%)'), gain_text);

    LivePrices.quotes.value = {
      'NVDA': LiveQuote('NVDA', 90.0, DateTime.utc(2026, 7, 17, 19, 56), '2026-07-17', 100.0, false),
    };
    await tester.pump();
    expect(find.text('\$900.00'), findsOneWidget);
    expect(color_of('↓ −\$100.00 (10.00%)'), loss_text);
    await chart.unmount(tester);
  });

  testWidgets('order yang menunggu untuk saham ini tampil dan bisa dibatalkan', (tester) async {
    serve(held: [nvda_position()], waiting: [stop_order()]);
    await open_stock(tester, const Size(1280, 900));
    expect(find.text('Open orders'), findsOneWidget);
    expect(find.textContaining('Waiting: sell 10 NVDA, stop \$95.00'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(log.any((request) => request.url.path == '/paper/orders/o1/cancel' && request.method == 'POST'), isTrue);
    expect(find.text('Open orders'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('stop-loss: tombol nonaktif tanpa saham, dengan keterangan', (tester) async {
    await open_stock(tester, const Size(1280, 900));
    await chart.press(tester, find.text('Stop-loss'));
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Set as stop order')).onPressed, isNull);
    expect(find.textContaining('first to set a stop'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('stop-loss: tombol mengisi jual + stop + harga + seluruh posisi', (tester) async {
    serve(held: [nvda_position(qty: 7)]);
    await open_stock(tester, const Size(1280, 900));
    await chart.press(tester, find.text('Stop-loss'));
    await chart.press(tester, find.text('Set as stop order'));
    expect(find.widgetWithText(TextField, '75.75'), findsOneWidget);
    expect(find.widgetWithText(TextField, '7'), findsOneWidget);
    expect(find.text('7 shares'), findsOneWidget);
    await tap(tester, find.text('Next'));
    expect(find.text('Stop at \$75.75'), findsOneWidget);
    await chart.unmount(tester);
  });

  for (final held in [false, true]) {
    testWidgets('tiket di HP 320 tanpa overflow, ${held ? 'dengan' : 'tanpa'} posisi', (tester) async {
      serve(held: held ? [nvda_position()] : []);
      await open_stock(tester, const Size(320, 700));
      await tap(tester, buy_button);
      expect(find.text('Order NVDA'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('type-limit')));
      await tester.enterText(find.byKey(const ValueKey('price')), '99');
    await tester.pump();
      await Scrollable.ensureVisible(tester.element(find.text('Max')), alignment: 0.5);
      await tester.tap(find.text('Max'));
      await chart.settle(tester);
      await Scrollable.ensureVisible(tester.element(find.text('Next')), alignment: 0.5);
      await tester.tap(find.text('Next'));
      await chart.settle(tester);
      expect(find.text('Confirm'), findsOneWidget);
      await Scrollable.ensureVisible(tester.element(find.text('Confirm')), alignment: 0.5);
      await tester.tap(find.text('Confirm'));
      await chart.settle(tester);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Done'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await chart.unmount(tester);
    });
  }
}
