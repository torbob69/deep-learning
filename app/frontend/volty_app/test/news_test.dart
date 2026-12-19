import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wind_kit/wind_kit.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/features/news.dart';
import 'package:volty_app/main.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/charts.dart' show Chart;
import 'package:volty_app/widgets/market.dart';
import 'package:volty_app/widgets/solar_icon.dart';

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

// hanya hari-hari ini yang punya berita; 2026-12-03 sengaja kosong untuk keadaan kosong
final days = {
  '2026-12-07': items,
  '2026-12-04': [for (var id = 101; id <= 103; id++) headline(id, 'negative', -0.5)],
  '2026-12-03': <Map<String, dynamic>>[],
};
var sectors = <Map<String, dynamic>>[];
// pencarian: jawaban per kata kunci boleh ditahan dulu lewat gerbang
final search_log = <String>[];
final gates = <String, Completer<void>>{};

Map<String, dynamic> search_answer(Uri uri) {
  final query = uri.queryParameters['q']!;
  final page = int.parse(uri.queryParameters['page']!);
  final total = query == 'zzz' ? 0 : 45;
  final count = total == 0 ? 0 : (page < 3 ? 20 : 5);
  return {
    'query': query,
    'total': total,
    'page': page,
    'page_size': 20,
    'items': [
      for (var i = 0; i < count; i++)
        {...headline(1000 + (page - 1) * 20 + i, 'positive', 0.5), 'title': '$query result ${(page - 1) * 20 + i + 1}'}
    ],
  };
}


Object respond(Uri uri) {
  final path = uri.path;
  if (path == '/news/search') return search_answer(uri);
  if (path == '/news/days') {
    return {
      'days': [for (final entry in days.entries) {'day': entry.key, 'count': entry.value.length}]
    };
  }
  if (path == '/news/today') {
    final day = uri.queryParameters['day'] ?? '2026-12-07';
    return {'sentiment_day': day, 'updated_at': '2026-12-07T10:00:00+00:00', 'items': days[day]};
  }
  if (path == '/sectors/today') return {'day': '2026-12-07', 'sectors': sectors, 'most_covered': []};
  if (path == '/paper/account') {
    return {
      'cash': 100000.0, 'initial_cash': 100000.0, 'equity': 100000.0, 'pnl': 0.0, 'realized_pnl': 0.0, 'positions': [],
      'open_orders': 0, 'notify': 'ab' * 16, 'market_open': true, 'note': '',
    };
  }
  if (path == '/paper/orders') return {'orders': []};
  if (path == '/paper/trades') return {'trades': []};
  if (path == '/stocks/live-prices') return {'items': []};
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
  // midden layar: pita harga dan bar bawah mengambang menutupi tepi
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    sectors = [];
    search_log.clear();
    gates.clear();
    Api.client = MockClient((request) async {
      if (request.url.path == '/news/search') {
        search_log.add('${request.url.queryParameters['q']}#${request.url.queryParameters['page']}');
        final gate = gates[request.url.queryParameters['q']];
        if (gate != null) await gate.future;
      }
      return http.Response(jsonEncode(respond(request.url)), 200);
    });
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

  testWidgets('halaman News: filter, urutan, jumlah, keadaan kosong, paging, tanpa grafik dan kotak saham', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    await tester.pumpWidget(const VoltyApp(initial_route: '/news'));
    await settle(tester);
    expect(find.text('Total portfolio'), findsNothing);
    expect(find.text('Market, past month'), findsNothing);
    expect(find.text('News sentiment, 30 days'), findsNothing);
    expect(find.text('Stocks'), findsNothing);
    expect(find.byType(Chart), findsNothing);
    double size_of(String title) => tester.widget<Text>(find.text(title)).style!.fontSize!;
    expect(size_of('Headline 1'), size_title);

    expect(find.text('Showing 1-20 of 26'), findsOneWidget);
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(find.text('Headline 21'), findsNothing);
    await press(tester, find.text('Next'));
    expect(find.text('Showing 21-26 of 26'), findsOneWidget);
    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(find.text('Headline 21'), findsOneWidget);
    expect(find.text('Headline 1'), findsNothing);
    expect(find.textContaining('Show more'), findsNothing);

    expect(find.textContaining('headlines ·'), findsNothing);
    expect(find.textContaining('Updated '), findsOneWidget);

    await press(tester, find.text('Positive'));
    expect(find.text('Showing 1-20 of 25'), findsOneWidget);
    expect(find.text('Page 1 of 2'), findsOneWidget);

    await press(tester, find.text('Sort: Latest'));
    await press(tester, find.text('Descending'));
    expect(size_of('Headline 25'), size_heading);
    expect(tester.getTopLeft(find.text('Headline 25')).dy, lessThan(tester.getTopLeft(find.text('Headline 24')).dy));

    await press(tester, find.text('Negative'));
    expect(find.text('No negative headlines for this day.'), findsOneWidget);
    await press(tester, find.text('Show all sentiments'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  Future<void> open_news(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    await tester.pumpWidget(const VoltyApp(initial_route: '/news'));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  }

  testWidgets('bar tanggal: label, catatan hari sentimen, sebelumnya, berikutnya, dan Today', (tester) async {
    await open_news(tester);
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);
    expect(find.text('News from 6 Dec 09:00 to 7 Dec 09:00 New York'), findsOneWidget);
    // rata kiri dan ringkas: catatan sejajar dengan tepi kiri bar, kontrol satu baris setinggi 36
    expect(tester.getTopLeft(find.byTooltip('Previous day')).dx, lessThan(40));
    expect(tester.getTopLeft(find.text('News from 6 Dec 09:00 to 7 Dec 09:00 New York')).dx, lessThan(60));
    expect(tester.getTopLeft(find.text('News from 6 Dec 09:00 to 7 Dec 09:00 New York')).dy -
        tester.getTopLeft(find.byTooltip('Previous day')).dy, lessThan(48));
    expect(tester.widget<IconButton>(find.ancestor(of: find.byWidgetPredicate((widget) => widget is SolarIcon && widget.name == 'alt-arrow-right'), matching: find.byType(IconButton))).onPressed, isNull);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Today')).onPressed, isNull);

    await press(tester, find.byTooltip('Previous day'));
    expect(find.text('Fri, 4 Dec 2026'), findsOneWidget);
    expect(find.text('News from 3 Dec 09:00 to 4 Dec 09:00 New York'), findsOneWidget);
    expect(find.text('Headline 101'), findsOneWidget);
    expect(find.text('Showing 1-3 of 3'), findsOneWidget);
    expect(find.text('Headline 1'), findsNothing);

    await press(tester, find.byTooltip('Next day'));
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);
    await press(tester, find.byTooltip('Previous day'));
    await press(tester, find.text('Today'));
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);
    expect(find.text('Headline 1'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('kalender hanya menawarkan hari yang punya berita', (tester) async {
    await open_news(tester);
    await press(tester, find.text('Mon, 7 Dec 2026'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    // 5 Dec tidak punya berita: pilihan tidak berubah
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);

    await press(tester, find.text('Mon, 7 Dec 2026'));
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('Fri, 4 Dec 2026'), findsOneWidget);
    expect(find.text('Headline 101'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('filter, urutan, dan hari baru kembali ke halaman 1', (tester) async {
    await open_news(tester);
    await press(tester, find.text('Next'));
    expect(find.text('Page 2 of 2'), findsOneWidget);
    await press(tester, find.text('Neutral'));
    expect(find.text('Showing 1-1 of 1'), findsOneWidget);
    await press(tester, find.text('All'));
    expect(find.text('Page 1 of 2'), findsOneWidget);

    await press(tester, find.text('Next'));
    await press(tester, find.text('Sort: Latest'));
    await press(tester, find.text('Ascending'));
    expect(find.text('Page 1 of 2'), findsOneWidget);

    await press(tester, find.text('Next'));
    await press(tester, find.byTooltip('Previous day'));
    expect(find.text('Showing 1-3 of 3'), findsOneWidget);
    await press(tester, find.byTooltip('Next day'));
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('sektor kembali ke halaman 1', (tester) async {
    sectors = [
      {'sector': 'Information Technology', 'n': 26, 's': 0.3, 'stocks': 1, 'badge': 'positive'}
    ];
    await open_news(tester);
    await press(tester, find.text('Next'));
    expect(find.text('Page 2 of 2'), findsOneWidget);
    await press(tester, find.text(short_sector('Information Technology')));
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('hari tanpa berita memberi keterangan kosong', (tester) async {
    await open_news(tester);
    await press(tester, find.byTooltip('Previous day'));
    await press(tester, find.byTooltip('Previous day'));
    expect(find.text('Thu, 3 Dec 2026'), findsOneWidget);
    expect(find.text('No news for this day.'), findsOneWidget);
    expect(find.textContaining('Showing'), findsNothing);
    await finish(tester);
  });

  test('berita langsung hanya berlaku untuk hari sentimen terbaru', () {
    expect(live_applies(null, '2026-12-07'), isTrue);
    expect(live_applies('2026-12-07', '2026-12-07'), isTrue);
    expect(live_applies('2026-12-04', '2026-12-07'), isFalse);
  });

  test('nomor halaman: pertama, terakhir, tetangga, dan celah', () {
    expect(page_numbers(1, 1), [1]);
    expect(page_numbers(2, 6), [1, 2, 3, null, 6]);
    expect(page_numbers(4, 6), [1, null, 3, 4, 5, 6]);
    expect(page_numbers(6, 6), [1, null, 5, 6]);
  });

  testWidgets('pencarian: jeda, minimal 2 huruf, mode hasil menyembunyikan bar tanggal dan peta', (tester) async {
    sectors = [
      {'sector': 'Information Technology', 'n': 26, 's': 0.3, 'stocks': 1, 'badge': 'positive'}
    ];
    await open_news(tester);
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);
    expect(find.text('Sector sentiment'), findsOneWidget);
    await press(tester, find.text('Next'));
    expect(find.text('Page 2 of 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'n');
    await tester.pump(const Duration(milliseconds: 400));
    expect(search_log, isEmpty);
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nvda');
    await tester.pump(const Duration(milliseconds: 200));
    expect(search_log, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    await settle(tester);
    expect(search_log, ['nvda#1']);
    expect(find.text("45 results for 'nvda'"), findsOneWidget);
    expect(find.text('Mon, 7 Dec 2026'), findsNothing);
    expect(find.text('Sector sentiment'), findsNothing);
    expect(find.text('nvda result 1'), findsOneWidget);
    expect(find.text('Page 1 of 3'), findsOneWidget);

    await press(tester, find.text('Next'));
    await press(tester, find.text('Next'));
    expect(search_log, ['nvda#1', 'nvda#2', 'nvda#3']);
    expect(find.text('Page 3 of 3'), findsOneWidget);
    expect(find.text('nvda result 41'), findsOneWidget);

    // hapus: kembali ke tampilan hari dengan hari dan halaman sebelumnya
    await press(tester, find.byTooltip('Clear search'));
    expect(find.text('Mon, 7 Dec 2026'), findsOneWidget);
    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(find.text('Headline 21'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('pencarian tanpa hasil, dan jawaban lama yang lambat tidak menimpa yang baru', (tester) async {
    await open_news(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 350));
    await settle(tester);
    expect(find.text("No news matches 'zzz'."), findsOneWidget);

    gates['slow'] = Completer<void>();
    await tester.enterText(find.byType(TextField), 'slow');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField), 'fast');
    await tester.pump(const Duration(milliseconds: 350));
    await settle(tester);
    expect(find.text("45 results for 'fast'"), findsOneWidget);
    gates['slow']!.complete();
    await settle(tester);
    expect(find.text("45 results for 'fast'"), findsOneWidget);
    expect(find.textContaining("for 'slow'"), findsNothing);
    await finish(tester);
  });

  testWidgets('peta sektor: hijau, merah, netral, dan violet hanya untuk pilihan', (tester) async {
    await tester.pumpWidget(WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(
        theme: volty_theme(),
        home: Scaffold(
          body: SectorHeatmap(const [
            {'sector': 'Health Care', 'n': 2, 's': 0.3},
            {'sector': 'Energy', 'n': 4, 's': -0.03},
            {'sector': 'Real Estate', 'n': 0, 's': null},
            {'sector': 'Financials', 'n': 3, 's': 0.5},
          ], selected: 'Financials', on_select: (_) {}),
        ))));
    Color fill(String name) => tester
        .widget<Material>(find.ancestor(of: find.text(name), matching: find.byType(Material)).first)
        .color!;
    expect(fill('Health'), heat_gain);
    expect(fill('Energy'), heat_loss);
    expect(fill('Real Estate'), surface);
    expect(fill('Financials'), primary);
    expect(find.byWidgetPredicate((widget) => widget is SolarIcon && widget.name == 'check-circle'), findsOneWidget);
  });
}
