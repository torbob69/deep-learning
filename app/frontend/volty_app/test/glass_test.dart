import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'wind_app.dart';
import 'package:volty_app/widgets/common.dart';
import 'package:volty_app/widgets/glass.dart';

const stocks = [
  {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'},
  {'ticker': 'AMD', 'name': 'Advanced Micro Devices', 'sector': 'Information Technology'},
  {'ticker': 'COST', 'name': 'Costco Wholesale', 'sector': 'Consumer Staples'},
];

Future<void> pump_field(WidgetTester tester, {String? value, bool optional = false, required List<String?> picks}) async {
  for (final stock in stocks) {
    Api.directory[stock['ticker']!] = stock;
  }
  await tester.pumpWidget(wind_app(
      home: Scaffold(
          body: Padding(
              padding: const EdgeInsets.all(16),
              child: TickerField(stocks: stocks, value: value, optional: optional, on_selected: picks.add)))));
}

void main() {
  testWidgets('pemilih saham: daftar kaca, penyaringan, dan pilihan', (tester) async {
    final picks = <String?>[];
    await pump_field(tester, picks: picks);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    // seperti dropdown: semua saham muncul di atas permukaan kaca
    expect(find.byType(GlassSurface), findsOneWidget);
    expect(find.text('NVIDIA Corp.'), findsOneWidget);
    expect(find.text('Advanced Micro Devices'), findsOneWidget);
    expect(find.text('Costco Wholesale'), findsOneWidget);
    // nama juga dicari, bukan hanya ticker
    await tester.enterText(find.byType(TextField), 'micro');
    await tester.pump();
    expect(find.text('Advanced Micro Devices'), findsOneWidget);
    expect(find.text('NVIDIA Corp.'), findsNothing);
    await tester.tap(find.text('Advanced Micro Devices'));
    await tester.pump();
    expect(picks, ['AMD']);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'AMD');
    expect(find.byType(GlassSurface), findsNothing);
  });

  testWidgets('pemilih saham: pilihan awal membuka seluruh daftar, teks liar dikembalikan, "No stock" melepas pilihan', (tester) async {
    final picks = <String?>[];
    await pump_field(tester, value: 'NVDA', optional: true, picks: picks);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'NVDA');
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(find.text('No stock'), findsOneWidget);
    expect(find.text('Costco Wholesale'), findsOneWidget);
    // teks yang bukan pilihan kembali ke pilihan terakhir saat fokus hilang
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'NVDA');
    expect(picks, isEmpty);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.text('No stock'));
    await tester.pump();
    expect(picks, [null]);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
  });

  testWidgets('menu berkaca: buka, pilih menutup, Esc dan ketukan di luar menutup', (tester) async {
    var chosen = 'Latest';
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: Center(
      child: StatefulBuilder(
          builder: (context, set_state) => GlassMenuButton(
                button: (context, toggle) => TextButton(onPressed: toggle, child: Text('Sort: $chosen')),
                items: (close) => [
                  for (final name in ['Latest', 'Ascending'])
                    GlassMenuItem(name, selected: chosen == name, on_tap: () {
                      set_state(() => chosen = name);
                      close();
                    }),
                ],
              )),
    ))));
    expect(find.byType(GlassSurface), findsNothing);
    await tester.tap(find.text('Sort: Latest'));
    await tester.pump();
    expect(find.byType(GlassSurface), findsOneWidget);
    expect(find.text('Ascending'), findsOneWidget);
    await tester.tap(find.text('Ascending'));
    await tester.pump();
    expect(chosen, 'Ascending');
    expect(find.byType(GlassSurface), findsNothing);
    // Esc menutup
    await tester.tap(find.text('Sort: Ascending'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(GlassSurface), findsNothing);
    // ketukan di luar menutup, tanpa memilih apa pun
    await tester.tap(find.text('Sort: Ascending'));
    await tester.pump();
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(find.byType(GlassSurface), findsNothing);
    expect(chosen, 'Ascending');
  });

  testWidgets('dialog berkaca: terbuka tanpa memudarkan blurnya, Esc dan ketukan di luar menutup', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => show_glass_dialog(context, builder: (dialog) => const Text('Inside')),
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(GlassSurface), findsOneWidget);
    expect(find.text('Inside'), findsOneWidget);
    // di web opacity di atas elemen blur mematikan backdrop-filter, jadi hanya GlassBlur sendiri yang memudar
    final glass_box = find.byType(GlassSurface);
    expect(find.ancestor(of: glass_box, matching: find.byType(FadeTransition)), findsNothing);
    expect(tester.getSize(glass_box).width, lessThanOrEqualTo(480));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsNothing);
  });
}
