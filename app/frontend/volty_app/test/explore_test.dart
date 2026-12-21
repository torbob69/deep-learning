import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/features/browse.dart' show BrowseTab;
import 'package:volty_app/main.dart';
import 'package:volty_app/widgets/common.dart' show TextTab;
import 'app_test.dart' as app;

const spy = {
  'ticker': 'SPY', 'name': 'State Street SPDR S&P 500 ETF Trust', 'sector': 'ETF', 'kind': 'etf', 'tier': 'extended',
  'day': '2026-07-17', 'close': 600.0, 'change': 0.01,
};
const abt = {
  'ticker': 'ABT', 'name': 'Abbott Laboratories', 'sector': 'Health Care', 'kind': 'stock', 'tier': 'extended',
  'day': '2026-07-17', 'close': 130.0, 'change': -0.02,
};

final requests = <Uri>[];

Object respond(Uri url) {
  final path = url.path, query = url.queryParameters;
  if (path == '/stocks/browse') {
    var items = [spy, abt];
    if (query['kind'] == 'etf') items = [spy];
    if (query['tickers'] != null) items = items.where((item) => query['tickers']!.split(',').contains(item['ticker'])).toList();
    if (query['q'] == 'zzzz') items = [];
    return {'total': items.length, 'page': 1, 'page_size': 25, 'items': items};
  }
  if (path == '/stocks/SPY') {
    return {
      'ticker': 'SPY', 'name': spy['name'], 'sector': 'ETF', 'kind': 'etf', 'tier': 'extended',
      'price': {'day': '2026-07-17', 'close': 600.0, 'change': 0.01},
      'live': {
        'ticker': 'SPY', 'price': 601.5, 'ts': DateTime.now().toUtc().toIso8601String(), 'session_day': '2026-07-17',
        'prev_close': 600.0, 'prev_close_day': '2026-07-16', 'stale': false, 'market_open': true,
      },
      'sentiment': null,
      'volatility': null,
    };
  }
  if (path.startsWith('/stocks/SPY/') && path != '/stocks/SPY/prices' && path != '/stocks/SPY/intraday' &&
      path != '/stocks/SPY/quote' && path != '/stocks/SPY/dividends') {
    throw StateError('an extended stock has no $path');
  }
  final replaced = path.replaceFirst('/stocks/SPY/', '/stocks/NVDA/');
  return app.respond(replaced, query);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> close_app(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

void main() {
  setUp(() {
    Api.reset_cache();
    Api.directory.clear();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    requests.clear();
    Api.client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(jsonEncode(respond(request.url)), 200);
    });
  });

  testWidgets('Explore lists stocks and ETFs, filters by kind and shows an empty result', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TextTab, 'Explore'));
    await settle(tester);
    expect(find.text('2 results'), findsOneWidget);
    // the logo falls back to the ticker letters, so the symbol shows twice
    expect(find.text('SPY'), findsWidgets);
    expect(find.text('ETF'), findsOneWidget);
    expect(find.text('Abbott Laboratories'), findsOneWidget);
    expect(find.text('\$600.00'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextTab, 'ETFs'));
    await settle(tester);
    expect(find.text('1 result'), findsOneWidget);
    expect(find.text('Abbott Laboratories'), findsNothing);
    expect(requests.last.queryParameters['kind'], 'etf');
    await tester.tap(find.widgetWithText(TextTab, 'All'));
    await settle(tester);
    await tester.enterText(find.descendant(of: find.byType(BrowseTab), matching: find.byType(TextField)), 'zzzz');
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(find.textContaining('No match'), findsOneWidget);
    expect(requests.last.queryParameters['q'], 'zzzz');
    // the name is remembered for the rest of the app
    expect(Api.directory['SPY']?['tier'], 'extended');
    await close_app(tester);
  });

  testWidgets('an extended stock opens with its price, trade buttons and no news, forecast or compare', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const VoltyApp(initial_route: '/stocks/SPY'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('State Street SPDR S&P 500 ETF Trust'), findsOneWidget);
    expect(find.textContaining('\$601.50'), findsWidgets);
    expect(LivePrices.quotes.value['SPY']?.price, 601.5);
    expect(find.textContaining('only available for the 50 featured stocks'), findsOneWidget);
    expect(find.text('Dividends and splits'), findsOneWidget);
    expect(find.text('Compare'), findsNothing);
    expect(find.text('Stop-loss'), findsNothing);
    expect(find.text('Price range'), findsNothing);
    expect(find.text('Last 8 hours'), findsNothing);
    expect(find.text('Bid / Ask, IEX'), findsOneWidget);
    await close_app(tester);
  });

  testWidgets('the Watchlist page shows a starred ETF with its daily close', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Api.watchlist.value = ['SPY'];
    await tester.pumpWidget(const VoltyApp(initial_route: '/watchlist'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Other US stocks and ETFs, daily close'), findsOneWidget);
    expect(find.text('SPY'), findsWidgets);
    expect(find.text('1 stock'), findsOneWidget);
    expect(requests.where((url) => url.path == '/stocks/browse').last.queryParameters['tickers'], 'SPY');
    await close_app(tester);
  });
}
