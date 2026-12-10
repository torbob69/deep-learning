import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/features/headline_check.dart';
import 'package:volty_app/theme.dart';
import 'package:wind_kit/wind_kit.dart';

final posts = <Map<String, dynamic>>[];
var fail_check = false;

// cukup lama untuk jeda "membaca" dan jeda sebelum boleh kirim lagi
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> open(WidgetTester tester, [double width = 1280]) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(
          theme: volty_theme(),
          home: const Scaffold(
              body: SingleChildScrollView(padding: EdgeInsets.all(16), child: HeadlineCheckPage())))));
  await settle(tester);
}

Color? field_color(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField).first).style!.color;

void main() {
  setUp(() {
    Api.reset_cache();
    posts.clear();
    fail_check = false;
    Api.client = MockClient((request) async {
      if (request.url.path == '/stocks') {
        return http.Response(jsonEncode([
          {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'}
        ]), 200);
      }
      posts.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (fail_check) return http.Response(jsonEncode({'detail': 'model sentimen belum siap'}), 503);
      return http.Response(
          jsonEncode({
            'label': 'negative',
            'probs': {'negative': 0.88, 'neutral': 0.08, 'positive': 0.04},
            'score': -0.84,
            'confidence': 0.88,
            'inference_ms': 142,
            'stock': {'ticker': 'NVDA', 's_today': 0.28, 'n_today': 3, 's_with_headline': 0.01},
          }),
          200);
    });
  });

  testWidgets('kosong, lalu contoh dinilai dan diberi warna sentimen', (tester) async {
    await open(tester);
    // sebelum ada hasil: tanpa placeholder, tanpa tempat angka kosong, contoh di kolom hasil
    expect(tester.widget<TextField>(find.byType(TextField).first).decoration!.hintText, isNull);
    for (final absent in ['—', 'Not scored yet', 'Positive', 'Neutral', '0/300']) {
      expect(find.text(absent), findsNothing);
    }
    expect(find.textContaining('Model confidence'), findsNothing);
    expect(find.textContaining('Inference time'), findsNothing);
    final field = find.byType(TextField).first;
    expect(tester.getTopLeft(find.text('Made-up examples')).dx, greaterThan(tester.getTopRight(field).dx));
    await tester.tap(find.text(example_headlines.first));
    await settle(tester);
    expect(posts.single, {'text': example_headlines.first, 'client_id': Api.client_id});
    expect(find.text('Negative'), findsNWidgets(2));
    expect(find.text('−0.84'), findsOneWidget);
    expect(find.text('88.0%'), findsOneWidget);
    expect(find.textContaining('142 ms'), findsOneWidget);
    expect(find.text('Effect on sentiment for NVDA'), findsOneWidget);
    expect(find.text('+0.28'), findsOneWidget);
    expect(find.text('+0.01'), findsOneWidget);
    expect(find.text('Made-up example, not real news'), findsOneWidget);
    expect(field_color(tester), loss_text);
    // hasil mengambil tempat contoh; contoh pindah ke bawah bidang tulis
    expect(tester.getTopLeft(find.text('−0.84')).dx, greaterThan(tester.getTopRight(field).dx));
    expect(tester.getTopLeft(find.text('Made-up examples')).dy, greaterThan(tester.getBottomLeft(field).dy));
    expect(find.text('${example_headlines.first.length}/300'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Something else');
    await settle(tester);
    expect(field_color(tester), ink);
    expect(find.text('Result for this made-up example'), findsOneWidget);
    expect(find.text('Made-up example, not real news'), findsNothing);
  });

  testWidgets('Ctrl dan Cmd + Enter mengirim; isian kosong ditolak', (tester) async {
    await open(tester);
    await tester.tap(find.text('Check sentiment'));
    await settle(tester);
    expect(find.text('Type or paste a headline first.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(posts, isEmpty);

    await tester.enterText(find.byType(TextField).first, '  Own headline  ');
    for (final modifier in [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.metaLeft]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(modifier);
      await settle(tester);
    }
    expect(posts.map((body) => body['text']), ['Own headline', 'Own headline']);
    expect(find.text('Type or paste a headline first.'), findsNothing);
  });

  testWidgets('kegagalan server bisa dicoba lagi', (tester) async {
    fail_check = true;
    await open(tester);
    await tester.tap(find.text(example_headlines.last));
    await settle(tester);
    expect(find.text('The sentiment model is not ready yet. Please try again shortly.'), findsOneWidget);
    fail_check = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('−0.84'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('tidak bisa dikirim bertubi-tubi', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'Own headline');
    await tester.tap(find.text('Check sentiment'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Reading…'), findsOneWidget);
    expect(find.text('−0.84'), findsNothing);
    await tester.tap(find.text('Reading…'), warnIfMissed: false);
    await tester.pump(reading_time);
    await tester.pump();
    expect(find.text('−0.84'), findsOneWidget);
    expect(find.text('Wait ${cooldown_seconds}s'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(posts.length, 1);
    expect(find.text('Check sentiment'), findsOneWidget);
  });

  for (final width in [320.0, 600.0, 900.0, 1012.0, 1600.0]) {
    testWidgets('hasil tampil tanpa meluap di lebar $width', (tester) async {
      await open(tester, width);
      await tester.ensureVisible(find.text(example_headlines[1]));
      await tester.tap(find.text(example_headlines[1]));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'W' * 300);
      await settle(tester);
      expect(find.text('−0.84'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
