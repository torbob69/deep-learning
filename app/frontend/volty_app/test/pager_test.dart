import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/features/home.dart' show position_row_height_narrow, position_row_height_wide;
import 'package:volty_app/main.dart';
import 'package:volty_app/widgets/history.dart';
import 'package:volty_app/widgets/pager.dart';

import 'fake_auth.dart';
import 'history_test.dart' as history;
import 'home_test.dart' as home;
import 'wind_app.dart';
import 'package:volty_app/widgets/solar_icon.dart';

Finder tip(String message) => find.byWidgetPredicate((widget) => widget is Tooltip && widget.message == message);

class _List extends StatefulWidget {
  const _List(this.items, {super.key});
  final List<int> items;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  var page = 0;
  late var items = widget.items;

  void replace(List<int> value) => setState(() => items = value);

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final item in page_items(items, page)) Text('row $item'),
      Pager(total: items.length, page: page, on_page: (value) => setState(() => page = value)),
    ]);
  }
}

Future<void> mount(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(wind_app(home: child));
}

void main() {
  test('page_items slices and clamps', () {
    final items = [for (var i = 0; i < 12; i++) i];
    expect(page_items(items, 0), [0, 1, 2, 3, 4]);
    expect(page_items(items, 2), [10, 11]);
    expect(page_items(items, 9), [10, 11]);
    expect(page_items(<int>[], 3), isEmpty);
    expect(clamp_page(5, 4), 0);
    expect(clamp_page(6, 4), 1);
  });

  testWidgets('no pager with 5 or fewer items, pager from 6', (tester) async {
    await mount(tester, _List([for (var i = 0; i < 5; i++) i]));
    expect(find.byType(Pager), findsOneWidget);
    expect(tip('Next page'), findsNothing);
    expect(find.textContaining(' of '), findsNothing);
    await mount(tester, _List([for (var i = 0; i < 6; i++) i], key: UniqueKey()));
    expect(tip('Next page'), findsOneWidget);
    expect(find.text('1 to 5 of 6'), findsOneWidget);
  });

  testWidgets('next and previous change rows and label, ends are disabled', (tester) async {
    await mount(tester, _List([for (var i = 0; i < 12; i++) i]));
    expect(find.text('1 to 5 of 12'), findsOneWidget);
    expect(find.text('row 0'), findsOneWidget);
    await tester.tap(tip('Previous page'));
    await tester.pump();
    expect(find.text('1 to 5 of 12'), findsOneWidget);
    await tester.tap(tip('Next page'));
    await tester.pump();
    expect(find.text('6 to 10 of 12'), findsOneWidget);
    expect(find.text('row 5'), findsOneWidget);
    expect(find.text('row 0'), findsNothing);
    await tester.tap(tip('Next page'));
    await tester.pump();
    expect(find.text('11 to 12 of 12'), findsOneWidget);
    expect(find.text('row 11'), findsOneWidget);
    await tester.tap(tip('Next page'));
    await tester.pump();
    expect(find.text('11 to 12 of 12'), findsOneWidget);
    await tester.tap(tip('Previous page'));
    await tester.pump();
    expect(find.text('6 to 10 of 12'), findsOneWidget);
  });

  testWidgets('page is clamped when the list shrinks', (tester) async {
    final key = GlobalKey<_ListState>();
    await mount(tester, _List([for (var i = 0; i < 7; i++) i], key: key));
    await tester.tap(tip('Next page'));
    await tester.pump();
    expect(find.text('6 to 7 of 7'), findsOneWidget);
    key.currentState!.replace([for (var i = 0; i < 5; i++) i]);
    await tester.pump();
    expect(find.text('row 0'), findsOneWidget);
    expect(tip('Next page'), findsNothing);
  });

  testWidgets('semantics: labelled buttons, disabled at the start', (tester) async {
    final handle = tester.ensureSemantics();
    await mount(tester, _List([for (var i = 0; i < 12; i++) i]));
    final previous = tester.getSemantics(find.bySemanticsLabel('Previous page'));
    final next = tester.getSemantics(find.bySemanticsLabel('Next page'));
    expect(previous.flagsCollection.isEnabled, Tristate.isFalse);
    expect(next.flagsCollection.isEnabled, Tristate.isTrue);
    expect(next.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('buttons are 44 px tap targets', (tester) async {
    await mount(tester, _List([for (var i = 0; i < 12; i++) i]));
    final size = tester.getSize(tip('Next page'));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });

  group('history', () {
    final many = [
      for (var i = 0; i < 7; i++) history.trade('buy', DateTime.utc(2026, 12, 10, 14, 50 - i * 5), ticker: 'AAPL'),
      for (var i = 0; i < 4; i++) history.trade('buy', DateTime.utc(2026, 12, 9, 15, 0 - i), ticker: 'AAPL'),
    ];

    test('history_groups paginates by entry and repeats the day heading', () {
      final first = history_groups(many, const [], page: 0);
      expect(first.single.$1, '2026-12-10');
      expect(first.single.$2, hasLength(5));
      final second = history_groups(many, const [], page: 1);
      expect(second.map((group) => group.$1), ['2026-12-10', '2026-12-09']);
      expect(second.first.$2, hasLength(2));
      expect(second.last.$2, hasLength(3));
      expect(history_groups(many, const [], page: 2).single.$2, hasLength(1));
    });

    testWidgets('TradeHistory shows 5 per page with its pager and the heading again on the next page', (tester) async {
      var page = 0;
      await mount(
        tester,
        StatefulBuilder(builder: (context, set_state) {
          return TradeHistory(trades: many, now: history.now, page: page, on_page: (value) => set_state(() => page = value));
        }),
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsNothing);
      expect(find.text('1 to 5 of 11'), findsOneWidget);
      await tester.tap(tip('Next page'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('6 to 10 of 11'), findsOneWidget);
      expect(find.textContaining('trades this month', findRichText: true), findsOneWidget);
    });

    testWidgets('TradeHistory reserves the tallest page, so a page with two day headings does not move the pager', (tester) async {
      var page = 0;
      await mount(
        tester,
        StatefulBuilder(builder: (context, set_state) {
          return TradeHistory(trades: many, now: history.now, page: page, on_page: (value) => set_state(() => page = value));
        }),
      );
      final first_area = tester.getSize(find.byType(ReservedRows)).height;
      final first_pager = tester.getTopLeft(tip('Next page')).dy;
      await tester.tap(tip('Next page'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Yesterday'), findsOneWidget);
      expect(tester.getSize(find.byType(ReservedRows)).height, first_area);
      expect(tester.getTopLeft(tip('Next page')).dy, first_pager);
      await tester.tap(tip('Next page'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getSize(find.byType(ReservedRows)).height, first_area);
      expect(tester.getTopLeft(tip('Next page')).dy, first_pager);
    });

    testWidgets('TradeHistory with 5 entries has no pager', (tester) async {
      await mount(tester, TradeHistory(trades: many.take(5).toList(), now: history.now, on_page: (_) {}));
      expect(tip('Next page'), findsNothing);
    });
  });

  group('home tabs', () {
    setUp(() {
      Api.reset_cache();
      SharedPreferences.setMockInitialValues({});
      Auth.instance = signed_in_auth();
      Api.client_id = 'abcdef0123456789abcdef0123456789';
      LivePrices.quotes.value = {};
    });

    Future<void> open_home(WidgetTester tester, {double width = 1280}) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now().toUtc();
      home.serve(
        positions: [
          for (var i = 0; i < 12; i++)
            {'ticker': 'T${i.toString().padLeft(2, '0')}', 'qty': 1 + i, 'avg_cost': 10.0, 'price': 10.0, 'price_source': 'IEX', 'value': 10.0, 'unrealized': 0.0},
        ],
        orders: [
          for (var i = 0; i < 7; i++) {...home.filled, 'id': 'w$i', 'status': 'open', 'qty': 100 + i, 'created_at': now.toIso8601String()},
          for (var i = 0; i < 6; i++)
            {...home.filled, 'id': 'c$i', 'status': 'cancelled', 'created_at': now.subtract(Duration(minutes: i)).toIso8601String()},
        ],
      );
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await home.settle(tester);
    }

    testWidgets('positions: all holdings, 5 per page, page kept across tabs', (tester) async {
      await open_home(tester);
      expect(find.text('1 to 5 of 12'), findsOneWidget);
      expect(find.text('T00'), findsWidgets);
      expect(find.text('T04'), findsWidgets);
      expect(find.text('T05'), findsNothing);
      expect(find.textContaining('Show more'), findsNothing);
      await tester.tap(tip('Next page'));
      await home.settle(tester);
      expect(find.text('6 to 10 of 12'), findsOneWidget);
      expect(find.text('T05'), findsWidgets);
      await tester.tap(find.text('History'));
      await home.settle(tester);
      await tester.tap(find.text('Positions'));
      await home.settle(tester);
      expect(find.text('6 to 10 of 12'), findsOneWidget);
      expect(find.text('Simulate the 10 largest positions'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await home.unmount(tester);
    });

    testWidgets('waiting orders: 5 per page', (tester) async {
      await open_home(tester);
      await tester.tap(find.textContaining('Waiting orders'));
      await home.settle(tester);
      expect(find.byWidgetPredicate((widget) => widget is SolarIcon && widget.name == 'close-circle'), findsNWidgets(5));
      expect(find.text('1 to 5 of 7'), findsOneWidget);
      await tester.tap(tip('Next page'));
      await home.settle(tester);
      expect(find.byWidgetPredicate((widget) => widget is SolarIcon && widget.name == 'close-circle'), findsNWidgets(2));
      expect(find.text('6 to 7 of 7'), findsOneWidget);
      await home.unmount(tester);
    });

    testWidgets('history tab: 5 entries per page', (tester) async {
      await open_home(tester);
      await tester.tap(find.text('History'));
      await home.settle(tester);
      expect(find.textContaining('Cancelled: buy 5 NVDA'), findsNWidgets(5));
      expect(find.text('1 to 5 of 6'), findsOneWidget);
      await tester.tap(tip('Next page'));
      await home.settle(tester);
      expect(find.textContaining('Cancelled: buy 5 NVDA'), findsNWidgets(1));
      await home.unmount(tester);
    });

    double area_height(WidgetTester tester) => tester.getSize(find.byType(ReservedRows)).height;

    double pager_top(WidgetTester tester) => tester.getTopLeft(tip('Next page')).dy;

    for (final width in [1280.0, 320.0]) {
      for (final (tab, last_label) in [('Positions', '11 to 12 of 12'), ('Waiting orders', '6 to 7 of 7'), ('History', '6 to 6 of 6')]) {
        testWidgets('$tab at $width: the list area and the pager keep their place on a short last page', (tester) async {
          await open_home(tester, width: width);
          await tester.tap(find.textContaining(tab));
          await home.settle(tester);
          final first_area = area_height(tester);
          final first_pager = pager_top(tester);
          final first_top = tester.getTopLeft(find.byType(ReservedRows)).dy;
          var presses = 0;
          while (find.text(last_label).evaluate().isEmpty && presses < 4) {
            await tester.tap(tip('Next page'));
            await home.settle(tester);
            presses++;
          }
          expect(find.text(last_label), findsOneWidget);
          expect(area_height(tester), first_area);
          expect(tester.getTopLeft(find.byType(ReservedRows)).dy, first_top);
          expect(pager_top(tester), first_pager);
          expect(tester.takeException(), isNull);
          await home.unmount(tester);
        });
      }
    }

    testWidgets('a list with fewer than five rows keeps the height of five', (tester) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      home.serve();
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await home.settle(tester);
      expect(tester.getSize(find.byType(ReservedRows)).height, 5 * position_row_height_narrow);
      expect(find.text('Next page'), findsNothing);
      await home.unmount(tester);
    });

    testWidgets('an empty portfolio keeps the reserved height too', (tester) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      home.serve(positions: []);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await home.settle(tester);
      expect(tester.getSize(find.byType(ReservedRows)).height, 5 * position_row_height_wide);
      await home.unmount(tester);
    });

    testWidgets('phone 320: no overflow with the pager', (tester) async {
      await open_home(tester, width: 320);
      expect(find.text('1 to 5 of 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await home.unmount(tester);
    });
  });
}
