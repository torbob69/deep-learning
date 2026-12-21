import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/features/home.dart' show hero_figures_width, panel_body_size;
import 'package:volty_app/main.dart';
import 'package:volty_app/widgets/allocation_donut.dart' show Allocation, AllocationDonut, reset_allocation_view_for_test;
import 'package:volty_app/widgets/common.dart' show Panel;

import 'fake_auth.dart';
import 'home_test.dart' as home;

// Real Inter metrics: the default test font (Ahem) makes every glyph one em wide and hides wrapping problems.
Future<void> load_inter() async {
  final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
  final loader = FontLoader('Inter')..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Finder in_panel(String text) => find.descendant(of: find.byType(Panel), matching: find.text(text));

bool one_line(WidgetTester tester, Finder text, double font_size) => tester.getSize(text.first).height <= font_size * 1.6;

bool not_scaled(WidgetTester tester, Finder text) => (tester.getRect(text.first).width - tester.getSize(text.first).width).abs() < 0.01;

void main() {
  setUpAll(load_inter);

  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Auth.instance = signed_in_auth();
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    Api.watchlist.value = ['NVDA'];
  });

  final big_position = [
    {'ticker': 'NVDA', 'qty': 1000, 'avg_cost': 123.45, 'price': 110.0, 'price_source': 'IEX', 'value': 110000.0, 'unrealized': 0.0}
  ];

  for (final width in [1920.0, 1440.0, 1280.0, 1100.0, 900.0]) {
    testWidgets('real font $width: hero and allocation keep a small gap and nothing wraps', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      home.serve(rich: true, positions: big_position);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await home.settle(tester);
      expect(tester.takeException(), isNull);
      final figures_left = tester.getTopLeft(find.text('Total portfolio')).dx;
      final allocation = tester.getRect(find.byType(Allocation));
      final donut = tester.getRect(find.byType(AllocationDonut));
      expect(donut.width, inInclusiveRange(150, 220));
      final total = find.text('\$99,000.00'.replaceFirst('99,000', '209,000'));
      expect(allocation.left - (figures_left + hero_figures_width), inInclusiveRange(16, 56));
      expect(not_scaled(tester, total), isTrue, reason: 'the hero total fits without shrinking');
      expect(one_line(tester, find.text('Invested'), 14), isTrue);
      expect(one_line(tester, find.text('Market status'), 14), isTrue);
      expect(one_line(tester, find.text('Open'), 14), isTrue);
      expect(one_line(tester, find.textContaining('(109.00%)'), 17), isTrue);
      expect(find.text('since the start'), findsOneWidget);

      final row_value = in_panel('\$110,000.00');
      expect(row_value, findsWidgets);
      expect(one_line(tester, row_value, panel_body_size), isTrue, reason: 'position value does not wrap');
      expect(not_scaled(tester, row_value), isTrue, reason: 'position value is not scaled down');
      expect(one_line(tester, in_panel('NVDA'), panel_body_size), isTrue);
      await home.unmount(tester);
    });
  }

  for (final width in [1440.0, 1280.0, 900.0, 320.0]) {
    testWidgets('real font $width: switching the allocation view does not move the layout', (tester) async {
      reset_allocation_view_for_test();
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      home.serve(rich: true, positions: big_position);
      await tester.pumpWidget(const VoltyApp(initial_route: '/'));
      await home.settle(tester);
      List<double> tops() => [for (final panel in find.byType(Panel).evaluate()) tester.getTopLeft(find.byWidget(panel.widget)).dy];
      final height = tester.getSize(find.byType(Allocation)).height;
      final before = tops();
      for (final label in ['Bars', 'Treemap', 'Donut']) {
        await tester.tap(find.text(label));
        await home.settle(tester);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(Allocation)).height, height, reason: label);
        expect(tops(), before, reason: label);
      }
      await home.unmount(tester);
    });
  }

  testWidgets('real font 320: portfolio and watchlist tabs do not overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    home.serve(rich: true, positions: big_position);
    await tester.pumpWidget(const VoltyApp(initial_route: '/'));
    await home.settle(tester);
    expect(tester.takeException(), isNull);
    // the portfolio chart now sits above the tabs, so on a phone they start below the first screen
    await tester.ensureVisible(home.watchlist_tab());
    // ensureVisible leaves the tab under the top bar
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 160));
    await tester.pump();
    await tester.tap(home.watchlist_tab());
    await home.settle(tester);
    expect(tester.takeException(), isNull);
    expect(in_panel('NVDA'), findsWidgets);
    await home.unmount(tester);
  });
}
