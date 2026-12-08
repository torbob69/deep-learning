import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/features/news.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/market.dart';

Map<String, dynamic> headline(int id, String label, num score) => {
      'id': id,
      'title': 'Headline $id',
      'url': 'https://example.com',
      'source': 'test',
      'published_at': '2026-12-07T02:00:00+00:00',
      'label': label,
      'score': score,
      'tickers': ['NVDA'],
    };

// 25 positif (lebih dari satu halaman) dan satu netral; tidak ada yang negatif
final items = [
  for (var id = 1; id <= 25; id++) headline(id, 'positive', id / 100),
  headline(26, 'neutral', 0),
];

Object respond(String path) {
  if (path == '/news/today') {
    return {'sentiment_day': '2026-12-07', 'updated_at': '2026-12-07T10:00:00+00:00', 'items': items};
  }
  if (path == '/sectors/today') return {'day': '2026-12-07', 'sectors': [], 'most_covered': []};
  if (path == '/stocks') {
    return [
      {'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'sector': 'Information Technology'}
    ];
  }
  if (path.endsWith('/prices')) {
    return {
      'prices': [
        {'day': '2026-12-03', 'close': 150.0},
        {'day': '2026-12-04', 'close': 140.0}
      ]
    };
  }
  if (path.endsWith('/sentiment')) return {'series': []};
  return {};
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Api.client = MockClient((request) async => http.Response(jsonEncode(respond(request.url.path)), 200));
  });

  test('saring menurut label dan urutkan menurut skor, seri tetap terbaru dulu', () {
    final rows = [
      headline(1, 'neutral', 0.1),
      headline(2, 'negative', -0.8),
      headline(3, 'positive', 0.9),
      headline(4, 'neutral', 0.1),
    ];
    List<int> ids(String? sentiment, String sort) =>
        [for (final row in filter_news(rows, sentiment, sort)) row['id'] as int];
    expect(ids(null, 'latest'), [1, 2, 3, 4]);
    expect(ids(null, 'high'), [3, 1, 4, 2]);
    expect(ids(null, 'low'), [2, 1, 4, 3]);
    expect(ids('neutral', 'high'), [1, 4]);
  });

  testWidgets('filter, urutan, jumlah, keadaan kosong, dan paging', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(theme: volty_theme(), home: const Scaffold(body: SingleChildScrollView(child: NewsPage()))));
    await settle(tester);
    double size_of(String title) => tester.widget<Text>(find.text(title)).style!.fontSize!;
    expect(find.textContaining('26 headlines'), findsOneWidget);
    expect(size_of('Headline 1'), size_title);

    await press(tester, find.textContaining('Show more'));
    expect(find.textContaining('Show more'), findsNothing);

    await press(tester, find.text('Positive'));
    expect(find.textContaining('25 of 26 headlines'), findsOneWidget);
    expect(find.text('Show more (5 left)'), findsOneWidget);

    await press(tester, find.text('Sort: Latest'));
    await press(tester, find.text('Score: high to low'));
    expect(size_of('Headline 25'), size_heading);
    expect(tester.getTopLeft(find.text('Headline 25')).dy, lessThan(tester.getTopLeft(find.text('Headline 24')).dy));

    await press(tester, find.text('Negative'));
    expect(find.textContaining('0 of 26 headlines'), findsOneWidget);
    expect(find.text('No negative headlines for this day.'), findsOneWidget);
    await press(tester, find.text('Show all sentiments'));
    expect(find.textContaining('26 headlines'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('peta sektor: hijau, merah, netral, dan violet hanya untuk pilihan', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: volty_theme(),
        home: Scaffold(
          body: SectorHeatmap(const [
            {'sector': 'Health Care', 'n': 2, 's': 0.3},
            {'sector': 'Energy', 'n': 4, 's': -0.03},
            {'sector': 'Real Estate', 'n': 0, 's': null},
            {'sector': 'Financials', 'n': 3, 's': 0.5},
          ], selected: 'Financials', on_select: (_) {}),
        )));
    Color fill(String name) => tester
        .widget<Material>(find.ancestor(of: find.text(name), matching: find.byType(Material)).first)
        .color!;
    expect(fill('Health'), heat_gain);
    expect(fill('Energy'), heat_loss);
    expect(fill('Real Estate'), surface);
    expect(fill('Financials'), primary);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
