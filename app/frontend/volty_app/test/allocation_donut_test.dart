import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Tristate;
import 'package:flutter/services.dart' show FontLoader;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/solar_icon.dart';
import 'package:volty_app/widgets/allocation_donut.dart';
import 'package:volty_app/widgets/common.dart' show TextTab;
import 'package:volty_app/widgets/logo.dart' show Tappable;
import 'package:wind_kit/wind_kit.dart' hide tracking;

Future<void> load_inter() async {
  final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
  final loader = FontLoader('Inter')..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  setUpAll(load_inter);

  test('few large slices get a readable logo, tiny ones and cash do not', () {
    final slices = donut_slices([('NVDA', 40.0), ('AAPL', 40.0), ('MSFT', 0.5), ('Cash', 19.5)], donut_size);
    expect(slices.length, 4);
    expect(slices[0].has_logo, isTrue);
    expect(slices[1].has_logo, isTrue);
    expect(slices[2].has_logo, isFalse);
    expect(slices[3].has_logo, isFalse);
    expect(slices[1].tone, const Color(0xFF2A2A30));
  });

  test('thirty thin slices degrade without logos instead of overflowing', () {
    final holdings = [for (var i = 0; i < 30; i++) ('T$i', 1.0)];
    final slices = donut_slices(holdings, donut_size);
    expect(slices.length, 30);
    expect(slices.where((slice) => slice.has_logo), isEmpty);
  });

  test('single slice and empty portfolio', () {
    expect(donut_slices([('Cash', 100.0)], donut_size).length, 1);
    expect(donut_slices([('Cash', 0.0)], donut_size), isEmpty);
  });

  test('description lists every slice for screen readers', () {
    final text = allocation_description([('NVDA', 75.0), ('Cash', 25.0)]);
    expect(text, 'Allocation: NVDA 75.0%, Cash 25.0%');
  });

  testWidgets('donut renders one clipped logo per readable slice', (tester) async {
    await tester.pumpWidget(WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(theme: volty_theme(), home: const Scaffold(body: Allocation([('NVDA', 60.0), ('Cash', 40.0)]))),
    ));
    expect(find.byType(ClipPath), findsOneWidget);
    expect(find.bySemanticsLabel('Allocation: NVDA 60.0%, Cash 40.0%'), findsOneWidget);
  });

  test('squarify fills the rectangle with no overlap and areas follow values', () {
    final values = [40.0, 25.0, 15.0, 10.0, 6.0, 3.0, 1.0];
    final bounds = const Rect.fromLTWH(0, 0, 290, 190);
    final rects = squarify(values, bounds);
    expect(rects.length, values.length);
    var area = 0.0;
    for (final (index, rect) in rects.indexed) {
      area += rect.width * rect.height;
      expect(rect.width * rect.height, closeTo(values[index] / 100 * 290 * 190, 0.01));
      expect(bounds.inflate(0.001).contains(rect.topLeft) && bounds.inflate(0.001).contains(rect.bottomRight), isTrue);
      for (var other = index + 1; other < rects.length; other++) {
        final overlap = rect.intersect(rects[other]);
        expect(overlap.width > 0.001 && overlap.height > 0.001, isFalse);
      }
    }
    expect(area, closeTo(290 * 190, 0.01));
  });

  test('squarify handles one value, empty and zero input', () {
    expect(squarify([5.0], const Rect.fromLTWH(0, 0, 100, 50)), [const Rect.fromLTWH(0, 0, 100, 50)]);
    expect(squarify([], const Rect.fromLTWH(0, 0, 100, 50)), isEmpty);
    expect(squarify([0.0], const Rect.fromLTWH(0, 0, 100, 50)), isEmpty);
  });

  Future<void> pump_allocation(WidgetTester tester, List<(String, double)> slices, {double width = 400}) async {
    await tester.pumpWidget(WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(
        theme: volty_theme(),
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: width, child: Allocation(slices)))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  const twelve = [('NVDA', 30.0), ('AAPL', 20.0), ('MSFT', 15.0), ('TSLA', 10.0), ('AMZN', 5.0), ('Other', 12.0), ('Cash', 8.0)];

  testWidgets('switcher changes the view and hides the legend for bars and treemap', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await pump_allocation(tester, twelve);
    expect(find.byType(AllocationDonut), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Bars'));
    await tester.pumpAndSettle();
    expect(find.byType(AllocationBars), findsOneWidget);
    expect(find.byType(AllocationDonut), findsNothing);
    expect(find.text('NVDA'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Treemap'));
    await tester.pumpAndSettle();
    expect(find.byType(AllocationTreemap), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Donut'));
    await tester.pumpAndSettle();
    expect(find.byType(AllocationDonut), findsOneWidget);
  });

  testWidgets('chosen view is saved and restored after a restart', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await pump_allocation(tester, twelve);
    await tester.tap(find.bySemanticsLabel('Treemap'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('allocation_view'), 'treemap');
    reset_allocation_view_for_test();
    await load_allocation_view();
    await pump_allocation(tester, twelve);
    expect(find.byType(AllocationTreemap), findsOneWidget);
  });

  testWidgets('switcher is a plain text tab row: labelled, selected state exposed, 44 px tall, no icons', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    final handle = tester.ensureSemantics();
    await pump_allocation(tester, twelve);
    expect(tester.getSemantics(find.bySemanticsLabel('Donut')).flagsCollection.isSelected, Tristate.isTrue);
    expect(tester.getSemantics(find.bySemanticsLabel('Bars')).flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.getSemantics(find.bySemanticsLabel('Treemap')).flagsCollection.isSelected, Tristate.isFalse);
    expect(find.byType(TextTab), findsNWidgets(3));
    for (final label in ['Donut', 'Bars', 'Treemap']) {
      final tab = find.ancestor(of: find.text(label), matching: find.byType(Tappable));
      expect(tester.getSize(tab).height, greaterThanOrEqualTo(44));
    }
    expect(find.descendant(of: find.byType(TextTab), matching: find.byType(SolarIcon)), findsNothing);
    expect(find.byWidgetPredicate((widget) => widget is Text && widget.style?.fontFamily == 'Phosphor'), findsNothing);
    expect(find.byType(Tooltip), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Allocation: NVDA')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('selected tab is in primary_strong and the others are muted', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await choose_allocation_view(AllocationView.bars);
    await pump_allocation(tester, twelve);
    Color? colour(String label) => tester.widget<Text>(find.text(label)).style?.color ?? DefaultTextStyle.of(tester.element(find.text(label))).style.color;
    expect(colour('Bars'), primary_strong);
    expect(colour('Donut'), muted);
    expect(colour('Treemap'), muted);
  });

  const one = [('Cash', 100.0)];
  const three = [('NVDA', 60.0), ('AAPL', 30.0), ('Cash', 10.0)];
  final twelve_holdings = [for (var i = 0; i < 12; i++) ('T$i', 1000.0 - i * 50), ('Other', 900.0), ('Cash', 50000.0)];
  final cases = <String, List<(String, double)>>{'1 slice': one, '3 slices': three, '7 slices': twelve, '12 holdings': twelve_holdings};

  for (final width in [250.0, 288.0, 320.0, 400.0, 520.0]) {
    for (final entry in cases.entries) {
      testWidgets('panel height is the same in every view: ${entry.key}, slot $width px', (tester) async {
        SharedPreferences.setMockInitialValues({});
        reset_allocation_view_for_test();
        final heights = <double>[];
        for (final view in AllocationView.values) {
          await choose_allocation_view(view);
          await pump_allocation(tester, entry.value, width: width);
          expect(tester.takeException(), isNull);
          expect(find.byType(AllocationDonut).evaluate().isNotEmpty, view == AllocationView.donut);
          heights.add(tester.getSize(find.byType(Allocation)).height);
        }
        expect(heights[1], heights[0]);
        expect(heights[2], heights[0]);
        final box = allocation_donut_size(width, donut_size);
        expect(heights[0], allocation_header_height(width) + 4 + box);
      });
    }
  }

  testWidgets('height stays the same while the cross-fade runs and after a switch', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await pump_allocation(tester, twelve, width: 520);
    final before = tester.getSize(find.byType(Allocation)).height;
    await choose_allocation_view(AllocationView.treemap);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byType(Allocation)).height, before);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Allocation)).height, before);
  });

  testWidgets('treemap and bars fill the donut box; the legend fits beside the donut', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await pump_allocation(tester, twelve, width: 400);
    final donut = tester.getRect(find.byType(AllocationDonut));
    expect(donut.width, 170);
    final legend_bottom = tester.getRect(find.text('Cash').last).bottom;
    expect(legend_bottom, lessThanOrEqualTo(donut.bottom));
    await choose_allocation_view(AllocationView.treemap);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AllocationTreemap)), Size(400, donut.height));
    await choose_allocation_view(AllocationView.bars);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AllocationBars)).height, donut.height);
  });

  testWidgets('tabs move under the heading in a very narrow slot without changing the rule', (tester) async {
    SharedPreferences.setMockInitialValues({});
    reset_allocation_view_for_test();
    await pump_allocation(tester, three, width: 250);
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.text('Donut')).dy, greaterThan(tester.getBottomLeft(find.text('Allocation')).dy));
    expect(tester.getSize(find.byType(Allocation)).height, allocation_header_height(250) + 4 + allocation_donut_size(250, donut_size));
  });

  for (final view in AllocationView.values) {
    testWidgets('${view.name} view does not overflow at 320 px with 12 holdings', (tester) async {
      SharedPreferences.setMockInitialValues({});
      reset_allocation_view_for_test();
      await choose_allocation_view(view);
      final holdings = [for (var i = 0; i < 12; i++) ('T$i', 1000.0 - i * 50), ('Other', 900.0), ('Cash', 5000000.0)];
      await pump_allocation(tester, holdings, width: 288);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${view.name} view copes with one slice and zero value', (tester) async {
      SharedPreferences.setMockInitialValues({});
      reset_allocation_view_for_test();
      await choose_allocation_view(view);
      await pump_allocation(tester, [('Cash', 100.0)], width: 300);
      expect(tester.takeException(), isNull);
      await pump_allocation(tester, [('Cash', 0.0)], width: 300);
      expect(tester.takeException(), isNull);
    });
  }
}
