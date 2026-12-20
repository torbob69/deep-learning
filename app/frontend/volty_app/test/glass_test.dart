import 'dart:io';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/theme.dart';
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

  testWidgets('pemilih saham: browser mengambil fokus saat klik, daftar tetap ada sampai klik selesai', (tester) async {
    // di web, menekan item daftar membuat browser melepas fokus kolom; tanpa penjagaan daftar menutup sebelum klik selesai
    final picks = <String?>[];
    await pump_field(tester, picks: picks);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.down(tester.getCenter(find.text('Advanced Micro Devices')));
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await mouse.up();
    await tester.pump();
    expect(picks, ['AMD']);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'AMD');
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

  double luminance(Color color) {
    double channel(double value) => value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
  }

  double contrast(Color a, Color b) {
    final light = max(luminance(a), luminance(b));
    final dark = min(luminance(a), luminance(b));
    return (light + 0.05) / (dark + 0.05);
  }

  Color glass_over(Color backdrop, double alpha) => Color.alphaBlend(surface.withValues(alpha: alpha), backdrop);

  test('kaca: teks utama dan teks redup >= 4,5:1 di atas isian paling terang di app, dan kaca pekat di kontras tinggi', () {
    // blur 18 merata-ratakan garis tipis dan teks putih di belakang, jadi yang menentukan adalah isian terbesar yang paling terang
    final fills = [gain, loss, primary, primary_edge, surface_violet, border, outline_edge, well, background];
    final brightest = fills.reduce((a, b) => luminance(a) > luminance(b) ? a : b);
    for (final text in [ink, muted]) {
      expect(contrast(text, glass_over(brightest, glass_alpha)), greaterThanOrEqualTo(4.5), reason: 'teks $text di atas $brightest');
    }
    expect(contrast(ink, glass_over(Colors.white, glass_alpha_high_contrast)), greaterThanOrEqualTo(4.5));
    expect(contrast(muted, glass_over(Colors.white, glass_alpha_high_contrast)), greaterThanOrEqualTo(4.5));
  });

  testWidgets('permukaan: solid biasa, kaca 62% atau 92% (kontras tinggi) bila glass: true', (tester) async {
    Future<double> alpha_of({required bool high_contrast, bool glass = true}) async {
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(highContrast: high_contrast),
        child: wind_app(home: Scaffold(body: GlassSurface(glass: glass, child: const Text('x')))),
      ));
      final material = tester.widget<Material>(find.descendant(of: find.byType(GlassSurface), matching: find.byType(Material)));
      return material.color!.a;
    }

    expect(await alpha_of(high_contrast: false), closeTo(0.62, 0.01));
    expect(await alpha_of(high_contrast: true), closeTo(0.92, 0.01));
    expect(await alpha_of(high_contrast: false, glass: false), 1.0);
  });

  testWidgets('toast berkaca: SnackBar melayang berisi GlassSurface, lalu hilang', (tester) async {
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => show_toast(ScaffoldMessenger.of(context), 'Saved'), child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.descendant(of: find.byType(SnackBar), matching: find.byType(GlassSurface)), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('kalender berkaca: di dalam GlassSurface, memilih hari mengembalikan tanggalnya', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    DateTime? chosen;
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async => chosen = await show_glass_date_picker(context,
                        initial_date: DateTime(2026, 12, 7),
                        first_date: DateTime(2026, 12, 1),
                        last_date: DateTime(2026, 12, 10)),
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(GlassSurface), matching: find.byType(DatePickerDialog)), findsOneWidget);
    expect(tester.getSize(find.byType(GlassSurface)).width, lessThan(600));
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(chosen, DateTime(2026, 12, 4));
    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets('isi dialog berkaca: menggulir saat layar pendek, tombol tetap terlihat', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => show_glass_dialog<void>(context,
                        builder: (dialog) => GlassDialogBody(
                            title: 'Title',
                            content: const SizedBox(height: 600, child: Text('Tall')),
                            actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Done'))])),
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Done')).bottom, lessThanOrEqualTo(300));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Tall'), findsNothing);
  });

  test('semua popup melayang memakai pembantu kaca, tanpa dialog, laci, menu, atau snackbar bawaan', () {
    final banned = RegExp(r'\b(showDialog|showModalBottomSheet|showMenu|showDatePicker|showSnackBar|AlertDialog|SimpleDialog|'
        r'PopupMenuButton|MenuAnchor|DropdownMenu|DropdownButton)\b\s*[(<]');
    final allowed = {'glass.dart': 'showSnackBar'};
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final name = entity.uri.pathSegments.last;
      for (final match in banned.allMatches(entity.readAsStringSync())) {
        if (allowed[name] != match.group(1)) offenders.add('$name: ${match.group(1)}');
      }
    }
    expect(offenders, isEmpty);
  });
}
