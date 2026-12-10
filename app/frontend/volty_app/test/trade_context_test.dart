import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/widgets/common.dart' show ErrorBox;
import 'package:volty_app/widgets/trade_context.dart';

import 'chart_test.dart' as chart;
import 'fake_auth.dart';
import 'trade_test.dart' as trade;
import 'wind_app.dart';

/// Server tanpa harga harian, bar 5 menit, detail, dan berita: hanya harga live yang tersisa.
void serve_sparse() {
  Api.client = MockClient((request) async {
    final path = request.url.path;
    if (path == '/stocks/live-prices') return http.Response(jsonEncode(chart.respond(request.url)), 200);
    if (path == '/paper/account') return http.Response(jsonEncode({'detail': 'login diperlukan'}), 401);
    if (path == '/news/today') return http.Response(jsonEncode({'sentiment_day': '2026-07-19', 'items': []}), 200);
    if (path == '/news/search') return http.Response(jsonEncode({'items': []}), 200);
    return http.Response(jsonEncode({'detail': 'harga belum tersedia'}), 404);
  });
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await chart.settle(tester);
}

Future<void> show(WidgetTester tester, double width) async {
  chart.screen(tester, Size(width, 1400));
  await tester.pumpWidget(wind_app(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: TradeContext(ticker: 'NVDA', on_sell: (_) {}),
      ),
    ),
  ));
  await chart.settle(tester);
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Auth.instance = signed_in_auth();
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
  });

  testWidgets('dengan data lengkap: grafik, angka kunci, posisi, order menunggu, dan 4 berita', (tester) async {
    trade.serve(held: [trade.nvda_position()], waiting: [trade.stop_order()]);
    await show(tester, 480);
    expect(find.text('Last 3 months'), findsOneWidget);
    expect(find.text('Key figures'), findsOneWidget);
    expect(find.text('Previous close'), findsOneWidget);
    expect(find.text('\$100.00'), findsWidgets);
    expect(find.text('Open, 17 Jul'), findsOneWidget);
    expect(find.text('3-month range'), findsOneWidget);
    expect(find.textContaining('Volume,'), findsOneWidget);
    expect(find.textContaining('Sentiment,'), findsOneWidget);
    expect(find.text('Daily volatility'), findsOneWidget);
    expect(find.text('Your position'), findsOneWidget);
    expect(find.text('Open orders'), findsOneWidget);
    expect(find.text('Latest news'), findsOneWidget);
    expect(find.textContaining('Headline number'), findsNWidgets(4));
    expect(tester.takeException(), isNull);
    await chart.unmount(tester);
  });

  testWidgets('blok tanpa data tidak tampil, tanpa kotak error atau tanda strip', (tester) async {
    serve_sparse();
    await show(tester, 480);
    expect(find.text('Last 3 months'), findsNothing);
    expect(find.text('Your position'), findsNothing);
    expect(find.text('Open orders'), findsNothing);
    expect(find.text('Latest news'), findsNothing);
    expect(find.byType(ErrorBox), findsNothing);
    expect(find.text('-'), findsNothing);
    expect(find.text('Previous close'), findsOneWidget);
    expect(find.text('3-month range'), findsNothing);
    await chart.unmount(tester);
  });

  testWidgets('menyorot grafik menampilkan tanggal dan close hari itu', (tester) async {
    trade.serve();
    await show(tester, 480);
    expect(find.textContaining('Daily closes'), findsOneWidget);
    final paint = find.descendant(of: find.byType(TradeContext), matching: find.byType(CustomPaint)).first;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getTopLeft(paint) + const Offset(2, 40));
    await tester.pump();
    expect(find.textContaining('Close \$'), findsOneWidget);
    expect(find.textContaining('Daily closes'), findsNothing);
    await mouse.removePointer();
    await chart.unmount(tester);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('HP ${width.toInt()} px: tanpa overflow', (tester) async {
      trade.serve(held: [trade.nvda_position()], waiting: [trade.stop_order()]);
      await show(tester, width);
      expect(find.text('Key figures'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await chart.unmount(tester);
    });
  }

  testWidgets('halaman /trade lebar: data di kanan wizard, posisi di bawah wizard, dan tidak bergeser saat langkah berganti', (tester) async {
    trade.serve(held: [trade.nvda_position()]);
    await trade.open_stock(tester, const Size(1280, 1000));
    await press(tester, trade.buy_button);
    expect(find.text('Order NVDA'), findsOneWidget);
    final heading = find.text('Last 3 months');
    expect(tester.getTopLeft(heading).dx, greaterThan(tester.getTopRight(find.text('Order NVDA')).dx));
    final position = find.text('Your position');
    expect(tester.getTopLeft(position).dx, lessThan(tester.getTopLeft(heading).dx));
    expect(tester.getTopLeft(position).dy, greaterThan(tester.getTopLeft(find.text('Order type')).dy));
    final before = tester.getTopLeft(heading);
    await press(tester, find.byKey(const ValueKey('type-market')));
    expect(tester.getTopLeft(heading), before);
    expect(tester.takeException(), isNull);
    await chart.unmount(tester);
  });

  testWidgets('halaman /trade di HP: wizard dulu, data saham di bawahnya', (tester) async {
    trade.serve();
    await trade.open_stock(tester, const Size(390, 800));
    await press(tester, trade.buy_button);
    final title = find.text('Order NVDA');
    expect(title, findsOneWidget);
    final heading = find.text('Key figures', skipOffstage: false);
    expect(heading, findsOneWidget);
    expect(tester.getTopLeft(heading).dy, greaterThan(tester.getTopLeft(find.text('Order type')).dy));
    expect(tester.takeException(), isNull);
    await chart.unmount(tester);
  });
}
