import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/pager.dart';
import 'package:volty_app/widgets/waiting_bird.dart';
import 'package:volty_app/widgets/waiting_orders.dart';

import 'fake_auth.dart';
import 'home_layout_test.dart' show load_inter;
import 'home_test.dart' as home;
import 'wind_app.dart';

final now = DateTime.utc(2026, 7, 17, 18, 0);

Map<String, dynamic> order(String id, String ticker, String side, String type, int qty, {double? trigger, String? created}) => {
      'id': id,
      'ticker': ticker,
      'side': side,
      'type': type,
      'qty': qty,
      'limit_price': type == 'limit' ? trigger : null,
      'stop_price': type == 'stop' ? trigger : null,
      'status': 'open',
      'created_at': created ?? '2026-07-17T14:42:00+00:00',
    };

final four_orders = [
  order('1', 'NVDA', 'buy', 'limit', 10, trigger: 118.5),
  order('2', 'AAPL', 'sell', 'stop', 25, trigger: 226.0, created: '2026-07-16T19:08:00+00:00'),
  order('3', 'MSFT', 'buy', 'market', 5),
  order('4', 'META', 'sell', 'limit', 8, trigger: 612.0, created: '2026-07-13T15:15:00+00:00'),
];

const prices = {'NVDA': 121.02, 'AAPL': 231.4, 'MSFT': 438.1, 'META': 598.3};

class _Harness extends StatefulWidget {
  const _Harness(this.orders, {this.market_open = false, this.cancelled, this.fail = false});

  final List<Map<String, dynamic>> orders;
  final bool market_open;
  final List<String>? cancelled;
  final bool fail;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late var orders = [...widget.orders];
  var page = 0;
  var changes = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: WaitingOrders(
          orders: orders,
          page: page,
          on_page: (value) => setState(() => page = value),
          price_of: (ticker) => prices[ticker],
          market_open: widget.market_open,
          now: now,
          body_size: 16,
          meta_size: 14,
          on_cancel: (id) async {
            if (widget.fail) throw StateError('server said no');
            widget.cancelled?.add(id);
            orders = [for (final item in orders) if (item['id'] != id) item];
          },
          on_changed: () => setState(() => changes++),
        ),
      ),
    );
  }
}

Future<void> mount(WidgetTester tester, Widget child, {double width = 1200}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(wind_app(home: child));
  await tester.pump(const Duration(milliseconds: 300));
}

Finder tip(String message) => find.byWidgetPredicate((widget) => widget is Tooltip && widget.message == message);

double reserved_height(WidgetTester tester) => tester.getSize(find.byType(ReservedRows)).height;

void main() {
  setUpAll(load_inter);

  setUp(() {
    Api.directory
      ..clear()
      ..addAll({
        'NVDA': {'name': 'NVIDIA Corp.'},
        'AAPL': {'name': 'Apple Inc.'},
        'MSFT': {'name': 'Microsoft Corp.'},
        'META': {'name': 'Meta Platforms'},
      });
  });

  group('distance and value', () {
    test('a buy limit and a sell stop wait for the price to fall, a sell limit and a buy stop for it to rise', () {
      expect(distance_percent(four_orders[0], 121.02), closeTo((121.02 - 118.5) / 121.02 * 100, 1e-9));
      expect(distance_percent(four_orders[1], 231.4), closeTo((231.4 - 226.0) / 231.4 * 100, 1e-9));
      expect(distance_percent(four_orders[3], 598.3), closeTo((612.0 - 598.3) / 598.3 * 100, 1e-9));
      expect(distance_percent(order('5', 'NVDA', 'buy', 'stop', 1, trigger: 130), 120), closeTo(10 / 120 * 100, 1e-9));
    });

    test('a trigger the price already passed is 0 away, a market order or a missing price has no distance', () {
      expect(distance_percent(order('5', 'NVDA', 'buy', 'limit', 1, trigger: 125), 120), 0);
      expect(distance_percent(order('5', 'NVDA', 'sell', 'stop', 1, trigger: 125), 120), 0);
      expect(distance_percent(four_orders[2], 438.1), isNull);
      expect(distance_percent(four_orders[0], null), isNull);
    });

    test('the bar is full at 0 percent, empty at 8 percent or more', () {
      expect(proximity_fill(0), 1);
      expect(proximity_fill(4), 0.5);
      expect(proximity_fill(8), 0);
      expect(proximity_fill(20), 0);
    });

    test('estimated value is qty times the trigger, or qty times the price for a market order', () {
      expect(estimated_value(four_orders[0], 121.02), closeTo(1185.0, 1e-9));
      expect(estimated_value(four_orders[0], null), closeTo(1185.0, 1e-9));
      expect(estimated_value(four_orders[2], 438.1), closeTo(2190.5, 1e-9));
      expect(estimated_value(four_orders[2], null), isNull);
    });

    test('placed time is New York time with Today, Yesterday, a weekday, then a date', () {
      DateTime at(String iso) => DateTime.parse(iso);
      expect(placed_label(at('2026-07-17T14:42:00Z'), now), 'Today 10:42');
      expect(placed_label(at('2026-07-16T19:08:00Z'), now), 'Yesterday 15:08');
      expect(placed_label(at('2026-07-13T15:15:00Z'), now), 'Mon 11:15');
      expect(placed_label(at('2026-07-01T15:15:00Z'), now), '1 Jul 11:15');
    });
  });

  group('rendering', () {
    testWidgets('wide: header, tags, type, trigger, distance, value and cancel for four orders', (tester) async {
      await mount(tester, _Harness(four_orders), width: 1200);
      for (final heading in ['Stock', 'Type', 'Qty', 'Trigger', 'Distance', 'Est. value']) {
        expect(find.text(heading), findsOneWidget);
      }
      expect(find.text('Buy'), findsNWidgets(2));
      expect(find.text('Sell'), findsNWidgets(2));
      expect(find.text('Limit'), findsNWidgets(2));
      expect(find.text('Stop'), findsOneWidget);
      expect(find.text('Market'), findsOneWidget);
      expect(find.textContaining('Placed'), findsNothing);
      expect(find.text('2.1% away'), findsOneWidget);
      expect(find.text('2.3% away'), findsNWidgets(2));
      expect(find.text('Queued'), findsOneWidget);
      expect(find.text('\$118.50'), findsOneWidget);
      expect(find.text('\$1,185.00'), findsOneWidget);
      expect(find.text('\$2,190.50'), findsOneWidget);
      expect(find.text('Cancel'), findsNWidgets(4));
      expect(find.text('NVIDIA Corp.'), findsOneWidget);
      final tag = tester.widget<Container>(find.ancestor(of: find.text('Buy').first, matching: find.byType(Container)).first);
      expect((tag.decoration as BoxDecoration).color, gain);
      final sell_tag = tester.widget<Container>(find.ancestor(of: find.text('Sell').first, matching: find.byType(Container)).first);
      expect((sell_tag.decoration as BoxDecoration).color, loss);
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow: rows keep the essentials and the rest is behind the three dots', (tester) async {
      await mount(tester, _Harness(four_orders), width: 390);
      expect(find.text('Limit · 10'), findsOneWidget);
      expect(find.text('Market · 5'), findsOneWidget);
      expect(find.text('2.1% away'), findsOneWidget);
      expect(find.text('Queued'), findsOneWidget);
      expect(find.text('Buy'), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('^More about')), findsNWidgets(4));
      for (final hidden in ['Est. value', 'Trigger', 'Placed', 'Cancel', 'Cancel order']) {
        expect(find.text(hidden), findsNothing);
      }
      expect(reserved_height(tester), 5 * waiting_row_height_narrow);
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow: the three dots open an overlay with the other facts and Cancel', (tester) async {
      await mount(tester, _Harness(four_orders), width: 390);
      await tester.tap(find.bySemanticsLabel('More about buy NVDA order'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Limit, 10 shares'), findsOneWidget);
      expect(find.text('Trigger'), findsOneWidget);
      expect(find.text('\$118.50'), findsOneWidget);
      expect(find.text('\$1,185.00'), findsNWidgets(2));
      expect(find.text('Est. value'), findsOneWidget);
      expect(find.text('Today 10:42'), findsOneWidget);
      expect(find.text('Cancel order'), findsOneWidget);
      await tester.tapAt(const Offset(195, 40));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Cancel order'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing price shows a dash for distance and falls back to the trigger for the value', (tester) async {
      final unknown = order('9', 'ZZZZ', 'buy', 'limit', 10, trigger: 50.0);
      await mount(tester, _Harness([unknown]), width: 1200);
      expect(find.text('–'), findsOneWidget);
      expect(find.text('\$500.00'), findsOneWidget);
      expect(find.textContaining('away'), findsNothing);
    });

    testWidgets('with the market open a queued order still reads Queued', (tester) async {
      await mount(tester, _Harness(four_orders, market_open: true), width: 1200);
      expect(find.text('Queued'), findsOneWidget);
    });

    for (final width in [1200.0, 900.0, 390.0, 320.0]) {
      testWidgets('four orders and a full page fit at $width px without overflow', (tester) async {
        final many = [for (var i = 0; i < 6; i++) order('m$i', 'NVDA', i.isEven ? 'buy' : 'sell', i % 3 == 0 ? 'limit' : (i % 3 == 1 ? 'stop' : 'market'), 1000 + i, trigger: 1234.56)];
        await mount(tester, _Harness([...four_orders, ...many]), width: width);
        expect(tester.takeException(), isNull);
        await tester.tap(tip('Next page'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('pages', () {
    final many = [for (var i = 0; i < 7; i++) order('w$i', 'NVDA', 'buy', 'limit', 100 + i, trigger: 100.0)];

    for (final width in [1200.0, 320.0]) {
      testWidgets('at $width: 6 or more orders paginate 5 per page and the list keeps one height', (tester) async {
        await mount(tester, _Harness(many), width: width);
        final shown = width >= waiting_wide_width ? find.text('Cancel') : find.bySemanticsLabel(RegExp('^More about'));
        expect(shown, findsNWidgets(5));
        expect(find.text('1 to 5 of 7'), findsOneWidget);
        final full_page = reserved_height(tester);
        final pager_top = tester.getTopLeft(tip('Next page')).dy;
        await tester.tap(tip('Next page'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(shown, findsNWidgets(2));
        expect(find.text('6 to 7 of 7'), findsOneWidget);
        expect(reserved_height(tester), full_page);
        expect(tester.getTopLeft(tip('Next page')).dy, pager_top);
        expect(full_page, 5 * (width >= waiting_wide_width ? waiting_row_height_wide : waiting_row_height_narrow));
      });
    }

    testWidgets('four orders keep the height of five and have no pager', (tester) async {
      await mount(tester, _Harness(four_orders), width: 1200);
      expect(reserved_height(tester), 5 * waiting_row_height_wide);
      expect(tip('Next page'), findsNothing);
    });
  });

  group('cancel', () {
    testWidgets('cancelling asks the server, collapses the row, shows the toast and asks for a reload', (tester) async {
      final cancelled = <String>[];
      await mount(tester, _Harness(four_orders, cancelled: cancelled), width: 1200);
      final state = tester.state<_HarnessState>(find.byType(_Harness));
      final before = tester.getSize(find.byType(ReservedRows)).height;
      await tester.tap(find.text('Cancel').at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130));
      expect(cancelled, ['2']);
      expect(find.text('Order cancelled'), findsOneWidget);
      expect(find.text('AAPL'), findsOneWidget, reason: 'still collapsing');
      expect(state.changes, 0);
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.changes, 1);
      expect(find.text('AAPL'), findsNothing);
      expect(find.text('Cancel'), findsNWidgets(3));
      expect(tester.getSize(find.byType(ReservedRows)).height, before);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('with animations off the row goes at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await mount(tester, _Harness(four_orders), width: 1200);
      await tester.tap(find.text('Cancel').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.state<_HarnessState>(find.byType(_Harness)).changes, 1);
      expect(find.text('NVDA'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('a failed cancel keeps the old behaviour: no toast, just a reload', (tester) async {
      await mount(tester, _Harness(four_orders, fail: true), width: 1200);
      await tester.tap(find.text('Cancel').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Order cancelled'), findsNothing);
      expect(tester.state<_HarnessState>(find.byType(_Harness)).changes, 1);
      expect(find.text('NVDA'), findsWidgets);
    });

    testWidgets('the cancel target is at least 44 px and named for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await mount(tester, _Harness(four_orders), width: 1200);
      final size = tester.getSize(find.ancestor(of: find.text('Cancel').first, matching: find.byType(InkWell)).first);
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.bySemanticsLabel('Cancel buy NVDA order'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the page is clamped when the last order of the last page goes', (tester) async {
      final six = [for (var i = 0; i < 6; i++) order('w$i', 'NVDA', 'buy', 'limit', 100 + i, trigger: 100.0)];
      await mount(tester, _Harness(six), width: 1200);
      await tester.tap(tip('Next page'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Cancel'), findsNWidgets(1));
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Cancel'), findsNWidgets(5));
      expect(tip('Next page'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('empty state', () {
    testWidgets('the bird, a title and one short muted line sit inside the reserved height', (tester) async {
      await mount(tester, const _Harness([]), width: 1200);
      expect(find.byType(WaitingBird), findsOneWidget);
      expect(find.text('No waiting orders'), findsOneWidget);
      final line = find.text('Orders waiting for a price show here.');
      expect(line, findsOneWidget);
      expect('Orders waiting for a price show here.'.split(' ').length, lessThanOrEqualTo(8));
      expect(tester.widget<Text>(line).style!.color, muted);
      expect(reserved_height(tester), 5 * waiting_row_height_wide);
      expect(tester.getRect(find.byType(WaitingBird)).bottom, lessThan(tester.getRect(find.byType(ReservedRows)).bottom));
      expect(find.text('Cancel'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow: the empty state fits at 320 px', (tester) async {
      await mount(tester, const _Harness([]), width: 320);
      expect(find.text('No waiting orders'), findsOneWidget);
      expect(reserved_height(tester), 5 * waiting_row_height_narrow);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the clock runs a ticker while animations are on, and none is left after unmount', (tester) async {
      await mount(tester, const _Harness([]), width: 1200);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('with animations off no ticker runs at all', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(wind_app(home: const Scaffold(body: WaitingBird())));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('on Home', () {
    setUp(() {
      Api.reset_cache();
      SharedPreferences.setMockInitialValues({});
      Auth.instance = signed_in_auth();
      Api.client_id = 'abcdef0123456789abcdef0123456789';
      LivePrices.quotes.value = {};
      Api.watchlist.value = [];
    });

    void serve_with_cancel(List<Map<String, dynamic>> orders, List<String> cancelled) {
      home.serve(orders: orders);
      final base = Api.client;
      Api.client = MockClient((request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/cancel')) {
          final id = request.url.pathSegments[2];
          cancelled.add(id);
          orders.removeWhere((item) => item['id'] == id);
          return http.Response('{}', 201);
        }
        final copy = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
        return http.Response.fromStream(await base.send(copy));
      });
    }

    // wide rows carry Cancel itself, narrow rows keep it in the overlay behind the three dots
    Future<void> cancel_first(WidgetTester tester, double width) async {
      if (width >= waiting_wide_width) {
        await tester.tap(find.text('Cancel').first);
      } else {
        await tester.tap(find.bySemanticsLabel(RegExp('^More about')).first);
        await home.settle(tester);
        await tester.tap(find.text('Cancel order'));
      }
      await home.settle(tester);
    }

    for (final width in [1920.0, 390.0]) {
      testWidgets('at $width: cancel through Paper, toast, empty state stays on the tab, then it goes away', (tester) async {
        tester.view.physicalSize = Size(width, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final cancelled = <String>[];
        final created = DateTime.now().toUtc().toIso8601String();
        serve_with_cancel([
          {...home.filled, 'id': 'o1', 'type': 'limit', 'limit_price': 98.5, 'status': 'open', 'created_at': created},
          {...home.filled, 'id': 'o2', 'status': 'open', 'created_at': created},
        ], cancelled);
        await tester.pumpWidget(const VoltyApp(initial_route: '/'));
        await home.settle(tester);
        await tester.tap(find.text('Waiting orders (2)'));
        await home.settle(tester);
        final shown = width >= waiting_wide_width ? find.text('Cancel') : find.bySemanticsLabel(RegExp('^More about'));
        expect(shown, findsNWidgets(2));
        expect(find.text('10.5% away'), findsOneWidget);
        expect(find.text('Queued'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await cancel_first(tester, width);
        expect(cancelled, ['o1']);
        expect(find.text('Order cancelled'), findsOneWidget);
        expect(shown, findsNWidgets(1));
        expect(find.text('Waiting orders (1)'), findsOneWidget);

        await cancel_first(tester, width);
        expect(cancelled, ['o1', 'o2']);
        expect(find.text('No waiting orders'), findsOneWidget);
        expect(find.text('Waiting orders'), findsOneWidget);

        await tester.tap(find.text('Positions'));
        await home.settle(tester);
        expect(find.text('Waiting orders'), findsNothing);
        expect(tester.takeException(), isNull);
        await home.unmount(tester);
        expect(tester.binding.transientCallbackCount, 0);
      });
    }
  });
}
