import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/features/calendar.dart' show earnings_session;
import 'package:volty_app/main.dart';
import 'package:volty_app/widgets/common.dart' show TextTab;
import 'package:volty_app/widgets/stock_extras.dart' show thousands;
import 'app_test.dart' as app;

final requests = <Uri>[];

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> close_app(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 60));
}

Future<void> open(WidgetTester tester, String route, {double width = 1280}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(VoltyApp(initial_route: route));
  await settle(tester);
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    requests.clear();
    Api.client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(jsonEncode(app.respond(request.url.path, request.url.queryParameters)), 200);
    });
  });

  testWidgets('Portfolio shows the totals, the statistics, the positions and the profit by stock', (tester) async {
    await open(tester, '/portfolio');
    expect(tester.takeException(), isNull);
    expect(find.text('\$100,040.00'), findsOneWidget);
    expect(find.text('+\$40.00'), findsWidgets);
    expect(find.text('Cash'), findsWidgets);
    expect(find.text('Invested'), findsOneWidget);
    expect(find.text('Win rate'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('3 of 4 sells'), findsOneWidget);
    expect(find.text('Profit factor'), findsOneWidget);
    expect(find.text('Best trade'), findsOneWidget);
    expect(find.text('NVDA, 15 Jul'), findsOneWidget);
    expect(find.text('Biggest drop'), findsNothing);
    expect(find.text('Allocation'), findsOneWidget);
    expect(find.text('Positions'), findsOneWidget);
    expect(find.text('NVDA'), findsWidgets);

    await tester.tap(find.widgetWithText(TextTab, 'Profit by stock'));
    await settle(tester);
    expect(find.text('↑ +\$100.00'), findsOneWidget);
    expect(find.text('Realized'), findsWidgets);
    expect(requests.map((url) => url.path), containsAll(['/paper/account', '/paper/performance', '/paper/equity', '/paper/trades', '/paper/orders']));
    await close_app(tester);
  });

  testWidgets('Portfolio without any sell explains what will appear', (tester) async {
    Api.client = MockClient((request) async {
      final path = request.url.path;
      if (path != '/paper/performance') return http.Response(jsonEncode(app.respond(path, request.url.queryParameters)), 200);
      return http.Response(
          jsonEncode({
            'trades': {'closed': 0, 'wins': 0, 'losses': 0, 'win_rate': null, 'avg_win': null, 'avg_loss': null, 'profit_factor': null, 'best': null, 'worst': null},
            'days': {'days': 1, 'best': null, 'worst': null, 'drawdown': {'depth': 0.0, 'peak_day': null, 'trough_day': null}},
            'by_ticker': [],
            'trade_count': 1,
          }),
          200);
    });
    await open(tester, '/portfolio');
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Sell some shares and your win rate'), findsOneWidget);
    expect(find.text('Win rate'), findsNothing);
    await tester.tap(find.widgetWithText(TextTab, 'Profit by stock'));
    await settle(tester);
    expect(find.textContaining('Nothing realized yet'), findsOneWidget);
    await close_app(tester);
  });

  testWidgets('Portfolio: range tabs, position filters, search and history filters', (tester) async {
    await open(tester, '/portfolio');
    expect(find.text('15 Jul to 17 Jul'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextTab, '1W'));
    await settle(tester);
    expect(find.text('15 Jul to 17 Jul'), findsOneWidget);

    // NVDA is up 4%, so it is a gainer and not a loser
    expect(find.text('No positions match.'), findsNothing);
    await tester.tap(find.widgetWithText(TextTab, 'Losers'));
    await settle(tester);
    expect(find.text('No positions match.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextTab, 'Gainers'));
    await settle(tester);
    expect(find.text('No positions match.'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Filter stocks'), 'zzz');
    await settle(tester);
    expect(find.text('No positions match.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Filter stocks'), 'nvd');
    await settle(tester);
    expect(find.text('No positions match.'), findsNothing);

    await tester.tap(find.widgetWithText(TextTab, 'History'));
    await settle(tester);
    expect(find.text('NVDA'), findsWidgets);
    await tester.tap(find.widgetWithText(TextTab, 'Sells'));
    await settle(tester);
    expect(find.text('No trades in this range.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextTab, 'Buys'));
    await settle(tester);
    expect(find.text('No trades in this range.'), findsNothing);
    expect(tester.takeException(), isNull);
    await close_app(tester);
  });

  for (final width in [320.0, 900.0, 1600.0]) {
    testWidgets('Portfolio has no overflow at ${width.toInt()} px', (tester) async {
      await open(tester, '/portfolio', width: width);
      expect(tester.takeException(), isNull);
      expect(find.text('Profit by stock'), findsOneWidget);
      await close_app(tester);
    });
  }

  testWidgets('Calendar agenda groups events by day and filters them', (tester) async {
    SharedPreferences.setMockInitialValues({'calendar_view': 'agenda'});
    await open(tester, '/calendar');
    expect(tester.takeException(), isNull);
    // the date sits in a gutter: weekday, day number and month, not one line
    expect(find.text('Mon'), findsWidgets);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Earnings'), findsWidgets);
    expect(find.textContaining('After market close · Q2 2026 · EPS est. \$1.25'), findsOneWidget);
    expect(find.text('Ex-dividend'), findsOneWidget);
    expect(find.textContaining('\$0.04 per share, paid 3 Aug'), findsOneWidget);
    expect(find.text('Stock split'), findsOneWidget);
    expect(find.text('Split 4-for-1'), findsOneWidget);
    expect(find.text('US stock market closed: Independence Day (observed)'), findsOneWidget);
    expect(find.text('US stock market closes early at 13:00'), findsOneWidget);
    expect(requests.where((url) => url.path == '/calendar/events').last.queryParameters['days'], '90');

    await tester.tap(find.widgetWithText(TextTab, 'Earnings'));
    await settle(tester);
    expect(find.text('Ex-dividend'), findsNothing);
    expect(find.textContaining('US stock market closed'), findsNothing);

    await tester.tap(find.widgetWithText(TextTab, 'Dividends and splits'));
    await settle(tester);
    expect(find.text('Stock split'), findsOneWidget);
    expect(find.text('After market close · Q2 2026 · EPS est. \$1.25'), findsNothing);

    // the held NVDA position counts as "My stocks"; AMD is not held or starred
    await tester.tap(find.widgetWithText(TextTab, 'My stocks'));
    await settle(tester);
    expect(find.text('Ex-dividend'), findsOneWidget);
    expect(find.text('Stock split'), findsNothing);

    // the range only narrows what is shown; the server is asked once for the longest range
    await tester.tap(find.widgetWithText(TextTab, 'All'));
    await tester.tap(find.widgetWithText(TextTab, 'Next 7 days'));
    await settle(tester);
    expect(find.text('Earnings'), findsWidgets);
    expect(find.text('Stock split'), findsNothing);
    expect(find.textContaining('US stock market closed'), findsNothing);
    expect(requests.where((url) => url.path == '/calendar/events').length, 1);
    await close_app(tester);
  });

  testWidgets('Calendar view: radar, month grid, selected day, and the switch to the agenda', (tester) async {
    await open(tester, '/calendar');
    expect(tester.takeException(), isNull);
    expect(find.text('Jul 2026'), findsOneWidget);
    expect(find.text('Fri, 17 Jul 2026 · Today'), findsOneWidget);
    expect(find.text('Nothing scheduled this day.'), findsOneWidget);
    expect(find.text('Coming up'), findsOneWidget);

    await tester.tap(find.text('20'));
    await settle(tester);
    expect(find.text('Mon, 20 Jul 2026'), findsOneWidget);
    expect(find.textContaining('After market close · Q2 2026 · EPS est. \$1.25'), findsOneWidget);

    // events of the next month are reached with the month buttons
    await tester.tap(find.byWidgetPredicate((widget) => widget is Tooltip && widget.message == 'Next month'));
    await settle(tester);
    expect(find.text('Aug 2026'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextTab, 'Agenda'));
    await settle(tester);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Coming up'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('calendar_view'), 'agenda');
    expect(tester.takeException(), isNull);
    await close_app(tester);
  });

  for (final width in [320.0, 900.0, 1600.0]) {
    testWidgets('Calendar has no overflow at ${width.toInt()} px in either view', (tester) async {
      await open(tester, '/calendar', width: width);
      expect(tester.takeException(), isNull);
      await tester.tap(find.widgetWithText(TextTab, 'Agenda'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await close_app(tester);
    });
  }

  testWidgets('Calendar tells you when nothing matches', (tester) async {
    SharedPreferences.setMockInitialValues({'calendar_view': 'agenda'});
    Api.watchlist.value = [];
    Api.client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/paper/account') return http.Response(jsonEncode({'positions': [], 'cash': 1.0, 'equity': 1.0, 'initial_cash': 1.0, 'pnl': 0.0, 'realized_pnl': 0.0, 'notify': 'ab' * 16, 'market_open': true}), 200);
      return http.Response(jsonEncode(app.respond(path, request.url.queryParameters)), 200);
    });
    await open(tester, '/calendar');
    await tester.tap(find.widgetWithText(TextTab, 'My stocks'));
    await settle(tester);
    expect(find.textContaining('Nothing coming up for your watchlist or holdings'), findsOneWidget);
    await close_app(tester);
  });

  test('the portfolio chart axis shortens thousands so a label never wraps', () {
    expect(thousands(100000), '\$100K');
    expect(thousands(98000), '\$98K');
    expect(thousands(99821.18), '\$99.8K');
    expect(thousands(640), '\$640');
  });

  test('the earnings session names follow Finnhub codes', () {
    expect(earnings_session('bmo'), 'Before market open');
    expect(earnings_session('amc'), 'After market close');
    expect(earnings_session(''), 'Time not announced');
    expect(earnings_session(null), 'Time not announced');
  });

  testWidgets('the sidebar lists Portfolio and Calendar and opens them', (tester) async {
    await open(tester, '/');
    expect(find.text('Portfolio'), findsWidgets);
    expect(find.text('Calendar'), findsWidgets);
    await tester.tap(find.text('Calendar').first);
    await settle(tester);
    expect(find.textContaining('Earnings, ex-dividend dates, splits'), findsOneWidget);
    await close_app(tester);
  });
}
