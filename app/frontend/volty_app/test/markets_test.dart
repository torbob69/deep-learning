import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'extras_mock.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/features/stocks.dart';
import 'package:volty_app/main.dart';

const stocks = [
  {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'},
  {'ticker': 'AMD', 'name': 'Advanced Micro Devices', 'sector': 'Information Technology'},
  {'ticker': 'COST', 'name': 'Costco Wholesale', 'sector': 'Consumer Staples'},
];

const closes = {'NVDA': [100.0, 100.0], 'AMD': [100.0, 102.0], 'COST': [100.0, 90.0]};
const sigmas = {'NVDA': 0.048, 'AMD': 0.03, 'COST': 0.01};

Object respond(String path) {
  if (path == '/stocks') return stocks;
  if (path == '/stocks/live-sentiment') return {'items': []};
  if (path == '/stocks/live-prices') {
    return {
      'items': [
        {'ticker': 'NVDA', 'price': 104.0, 'ts': '2026-07-17T19:55:00+00:00', 'session_day': '2026-07-17',
         'prev_close': 100.0, 'prev_close_day': '2026-07-16', 'stale': false}
      ]
    };
  }
  final extra = respond_extras(path);
  if (extra != null) return extra;
  final match = RegExp(r'^/stocks/([A-Z]+)(/prices)?$').firstMatch(path);
  if (match == null) return {'items': [], 'series': [], 'bars': []};
  final ticker = match.group(1)!;
  if (match.group(2) != null) {
    return {
      'prices': [
        for (final (index, close) in closes[ticker]!.indexed) {'day': '2026-12-0${index + 3}', 'close': close}
      ]
    };
  }
  return {
    'ticker': ticker,
    'name': 'x',
    'sector': 'x',
    'price': {'day': '2026-12-04', 'close': 100.0, 'change': 0.0},
    'volatility': {'as_of_day': '2026-12-04', 'sigma_1': sigmas[ticker], 'level': 'high'},
  };
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> open_markets(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const VoltyApp(initial_route: '/stocks'));
  await settle(tester);
}

Finder in_page(String text) => find.descendant(of: find.byType(StocksPage), matching: find.text(text));

Future<void> close_app(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Api.client = MockClient((request) async => http.Response(jsonEncode(respond(request.url.path)), 200));
  });

  testWidgets('Markets opens on the stock list; sector filter still works', (tester) async {
    await open_markets(tester, 1280);
    expect(find.text('Markets'), findsWidgets);
    expect(find.text('3 stocks'), findsOneWidget);
    await tester.tap(in_page('Staples'));
    await settle(tester);
    expect(find.text('1 stocks'), findsOneWidget);
    expect(in_page('NVDA'), findsNothing);
    await close_app(tester);
  });

  testWidgets('Movers tab shows both boards with live prices and the tabs switch', (tester) async {
    await open_markets(tester, 1280);
    await tester.tap(in_page('Movers'));
    await settle(tester);
    expect(find.text('Top gainers'), findsOneWidget);
    expect(find.text('Most volatile'), findsOneWidget);
    expect(find.text('3 stocks'), findsNothing);
    // live price: NVDA 104 vs previous close 100 is +4%, so it leads the gainers
    expect(find.textContaining('104.00'), findsWidgets);
    final gainers_top = tester.getTopLeft(find.text('NVDA').first).dy;
    expect(gainers_top, lessThan(tester.getTopLeft(find.text('AMD').first).dy));
    await tester.tap(find.text('Top losers'));
    await settle(tester);
    expect(tester.getTopLeft(find.text('COST').first).dy, lessThan(tester.getTopLeft(find.text('AMD').first).dy));
    expect(tester.getTopLeft(find.text('4.80%')).dy, lessThan(tester.getTopLeft(find.text('1.00%')).dy));
    await tester.tap(find.text('Calmest'));
    await settle(tester);
    expect(tester.getTopLeft(find.text('1.00%')).dy, lessThan(tester.getTopLeft(find.text('4.80%')).dy));
    await close_app(tester);
  });

  testWidgets('tapping a row opens the stock page', (tester) async {
    await open_markets(tester, 1280);
    await tester.tap(find.text('COST').first);
    await settle(tester);
    expect(find.text('Stop-loss'), findsWidgets);
    await close_app(tester);
  });

  testWidgets('a mover row opens the stock page', (tester) async {
    await open_markets(tester, 1280);
    await tester.tap(in_page('Movers'));
    await settle(tester);
    await tester.tap(find.text('NVDA').first);
    await settle(tester);
    expect(find.text('Top gainers'), findsNothing);
    await close_app(tester);
  });

  testWidgets('Most active ranks by IEX volume and shows it', (tester) async {
    Api.client = MockClient((request) async {
      final path = request.url.path;
      if (path != '/stocks/live-prices') return http.Response(jsonEncode(respond(path)), 200);
      return http.Response(
          jsonEncode({
            'items': [
              for (final (ticker, volume) in [('NVDA', 120000), ('AMD', 9000000), ('COST', 2500000)])
                {
                  'ticker': ticker, 'price': 100.0, 'ts': '2026-07-17T19:55:00+00:00', 'session_day': '2026-07-17',
                  'prev_close': 100.0, 'prev_close_day': '2026-07-16', 'stale': false, 'volume': volume,
                }
            ]
          }),
          200);
    });
    await open_markets(tester, 1280);
    await tester.tap(in_page('Movers'));
    await settle(tester);
    await tester.tap(find.text('Most active'));
    await settle(tester);
    expect(find.text('IEX volume'), findsOneWidget);
    expect(find.text('9.0M'), findsOneWidget);
    expect(find.text('2.5M'), findsOneWidget);
    final top = [for (final ticker in ['AMD', 'COST', 'NVDA']) tester.getTopLeft(find.text(ticker).first).dy];
    expect(top[0], lessThan(top[1]));
    expect(top[1], lessThan(top[2]));
    await close_app(tester);
  });

  testWidgets('the stock page shows bid and ask, and its dividends and splits', (tester) async {
    await open_markets(tester, 1280);
    await tester.tap(find.text('COST').first);
    await settle(tester);
    expect(find.text('Bid / Ask, IEX'), findsOneWidget);
    expect(find.text('\$103.95'), findsOneWidget);
    expect(find.text('\$104.05'), findsOneWidget);
    expect(find.textContaining('Spread \$0.10 (0.10%)'), findsOneWidget);
    expect(find.text('Dividends and splits'), findsOneWidget);
    expect(find.textContaining('Last 12 months: \$0.16 per share, 0.15% of the price'), findsOneWidget);
    expect(find.text('Split 10-for-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close_app(tester);
  });

  testWidgets('the Dividends tab lists dividends and splits with ex-dates', (tester) async {
    await open_markets(tester, 1280);
    await tester.tap(in_page('Dividends'));
    await settle(tester);
    expect(find.text('Upcoming ex-dividend dates'), findsOneWidget);
    expect(find.text('30 Jul'), findsOneWidget);
    expect(find.text('\$0.04 per share'), findsOneWidget);
    expect(find.text('Split 4-for-1'), findsOneWidget);
    expect(find.text('3 stocks'), findsNothing);
    await close_app(tester);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('no overflow at ${width.toInt()} px on either tab', (tester) async {
      await open_markets(tester, width);
      expect(tester.takeException(), isNull);
      await tester.tap(in_page('Movers'));
      await settle(tester);
      expect(find.text('Top gainers'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close_app(tester);
    });
  }
}
