import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/widgets/order_ticket.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;
import 'package:volty_app/theme.dart';

import 'chart_test.dart' as chart;
import 'fake_auth.dart';
import 'trade_test.dart' as trade;

Completer<void>? gate;
var reject_with = 0;

void serve_orders() {
  trade.serve();
  final base = Api.client;
  Api.client = MockClient((request) async {
    if (request.url.path == '/paper/orders' && request.method == 'POST') {
      await gate?.future;
      if (reject_with != 0) {
        return http.Response(jsonEncode({'detail': 'Price moved'}), reject_with);
      }
    }
    final copy = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = request.body;
    return http.Response.fromStream(await base.send(copy));
  });
}

Widget ticket({bool calm = false}) => WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(390, 1400), disableAnimations: calm),
          child: Scaffold(body: SingleChildScrollView(child: OrderTicket(ticker: 'NVDA'))),
        ),
      ),
    );

Future<void> elapse(WidgetTester tester, int ms) async {
  for (var spent = 0; spent < ms; spent += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> to_review(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('type-market')));
  await chart.settle(tester);
  await tester.tap(find.text('Next'));
  await chart.settle(tester);
  expect(find.text('Review order'), findsOneWidget);
}

Future<void> boot(WidgetTester tester, {bool calm = false}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ticket(calm: calm));
  await chart.settle(tester);
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Auth.instance = signed_in_auth();
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    gate = null;
    reject_with = 0;
    serve_orders();
  });

  testWidgets('step bar announces the step', (tester) async {
    final handle = tester.ensureSemantics();
    await boot(tester);
    expect(find.bySemanticsLabel('Step 1 of 4, Type'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('type-market')));
    await chart.settle(tester);
    expect(find.bySemanticsLabel('Step 2 of 4, Amount'), findsOneWidget);
    await chart.unmount(tester);
    handle.dispose();
  });

  testWidgets('success sequence reaches the done content and leaves no ticker', (tester) async {
    await boot(tester);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));
    await elapse(tester, 1500);
    expect(find.text('Review order'), findsOneWidget);
    expect(find.byKey(const ValueKey('delivery-scene')), findsOneWidget);
    await elapse(tester, 2000);
    expect(find.text('Delivered'), findsOneWidget);
    await elapse(tester, 1500);
    expect(find.textContaining('Bought 1 NVDA'), findsOneWidget);
    expect(find.byKey(const ValueKey('delivery-scene')), findsNothing);
    await elapse(tester, 700);
    expect(tester.binding.transientCallbackCount, 0);
    await chart.unmount(tester);
  });

  testWidgets('a late response keeps the bird waiting, then it continues', (tester) async {
    gate = Completer<void>();
    await boot(tester);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await elapse(tester, 6000);
    expect(find.text('Review order'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    gate!.complete();
    await elapse(tester, 3000);
    await elapse(tester, 3000);
    expect(find.textContaining('Bought 1 NVDA'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('a rejected order shows the not accepted note and returns to review', (tester) async {
    reject_with = 400;
    await boot(tester);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await elapse(tester, 3200);
    expect(find.text('Order not accepted'), findsOneWidget);
    await elapse(tester, 3000);
    expect(find.text('Order not accepted'), findsNothing);
    expect(find.text('Review order'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Price moved'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('reduced motion skips the flight and fades to the result', (tester) async {
    await boot(tester, calm: true);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Review order'), findsOneWidget);
    expect(find.byKey(const ValueKey('delivery-scene')), findsNothing);
    await elapse(tester, 500);
    expect(find.textContaining('Bought 1 NVDA'), findsOneWidget);
    await elapse(tester, 400);
    expect(tester.binding.transientCallbackCount, 0);
    await chart.unmount(tester);
  });

  testWidgets('tapping the card skips to the result', (tester) async {
    await boot(tester);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));
    await elapse(tester, 1000);
    await tester.tap(find.byKey(const ValueKey('delivery-scene')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('Bought 1 NVDA'), findsOneWidget);
    await elapse(tester, 600);
    expect(tester.binding.transientCallbackCount, 0);
    await chart.unmount(tester);
  });

  testWidgets('leaving mid-sequence leaves no ticker behind', (tester) async {
    await boot(tester);
    await to_review(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));
    await elapse(tester, 1000);
    await tester.pumpWidget(const SizedBox());
    await elapse(tester, 5000);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}
