import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'wind_app.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/widgets/intraday_chart.dart';
import 'package:volty_app/widgets/market.dart';

LiveQuote quote(String ticker, double price, DateTime ts, {String day = '2026-12-09', double prev = 100}) =>
    LiveQuote(ticker, price, ts, day, prev, false);

Map<String, dynamic> bar_event(String ticker, DateTime ts, double close) => {
      'id': 1,
      'type': 'price.updated',
      'data': {
        'bars': [
          {'ticker': ticker, 'ts': ts.toIso8601String(), 'open': close, 'high': close, 'low': close, 'close': close, 'volume': 1}
        ]
      },
    };

void main() {
  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    LivePrices.quotes.value = {};
  });

  test('jam New York mengikuti daylight saving AS', () {
    expect(ny_clock(DateTime.utc(2026, 12, 9, 14, 30)), '09:30');
    expect(ny_clock(DateTime.utc(2026, 7, 17, 13, 30)), '09:30');
    // 8 Mar 2026 07:00 UTC: jam maju
    expect(ny_clock(DateTime.utc(2026, 3, 8, 6, 59)), '01:59');
    expect(ny_clock(DateTime.utc(2026, 3, 8, 7, 0)), '03:00');
    // 1 Nov 2026 06:00 UTC: jam mundur
    expect(ny_clock(DateTime.utc(2026, 11, 1, 5, 59)), '01:59');
    expect(ny_clock(DateTime.utc(2026, 11, 1, 6, 0)), '01:00');
    expect(ny_day(DateTime.utc(2026, 12, 10, 3, 0)), '2026-12-09');
    expect(ny_session_open(DateTime.utc(2026, 7, 17, 15)), DateTime.utc(2026, 7, 17, 13, 30));
    expect(ny_session_open(DateTime.utc(2026, 12, 9, 15)), DateTime.utc(2026, 12, 9, 14, 30));
  });

  test('event harga menimpa bar yang sama, mengabaikan yang lebih lama, dan tidak menyentuh saham lain', () {
    final ts = DateTime.utc(2026, 12, 9, 15, 0);
    LivePrices.quotes.value = {'NVDA': quote('NVDA', 104, ts), 'AMD': quote('AMD', 50, ts, prev: 50)};
    LivePrices.apply_event(bar_event('NVDA', ts, 105));
    expect(LivePrices.quotes.value['NVDA']!.price, 105);
    expect(LivePrices.quotes.value['NVDA']!.change, closeTo(0.05, 1e-9));
    LivePrices.apply_event(bar_event('NVDA', ts.subtract(const Duration(minutes: 5)), 90));
    expect(LivePrices.quotes.value['NVDA']!.price, 105);
    LivePrices.apply_event(bar_event('NVDA', ts.add(const Duration(minutes: 5)), 106));
    expect(LivePrices.quotes.value['NVDA']!.ts, ts.add(const Duration(minutes: 5)));
    LivePrices.apply_event(bar_event('ZZZ', ts, 1));
    expect(LivePrices.quotes.value.keys, unorderedEquals(['NVDA', 'AMD']));
    expect(LivePrices.quotes.value['AMD']!.price, 50);
  });

  test('sesi baru: acuan close kemarin diambil ulang dari server', () async {
    var requests = 0;
    Api.client = MockClient((request) async {
      requests++;
      return http.Response(
          jsonEncode({
            'items': [
              {'ticker': 'NVDA', 'price': 111.0, 'ts': '2026-12-10T14:35:00+00:00', 'session_day': '2026-12-10',
               'prev_close': 105.0, 'stale': false}
            ]
          }),
          200);
    });
    LivePrices.quotes.value = {'NVDA': quote('NVDA', 104, DateTime.utc(2026, 12, 9, 20, 55))};
    LivePrices.apply_event(bar_event('NVDA', DateTime.utc(2026, 12, 10, 14, 35), 111));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(requests, 1);
    expect(LivePrices.quotes.value['NVDA']!.prev_close, 105);
  });

  test('Quote: harga live hanya dipakai kalau diminta; load_quotes (simulator) tetap harian', () {
    LivePrices.quotes.value = {'NVDA': quote('NVDA', 120, DateTime.utc(2026, 12, 9, 15))};
    final daily = Quote('NVDA', [100, 110], ['2026-12-08', '2026-12-09']);
    expect(daily.close, 110);
    expect(daily.change, closeTo(0.1, 1e-9));
    final live = daily.with_live();
    expect(live.close, 120);
    expect(live.change, closeTo(0.2, 1e-9));
    expect(live.closes, daily.closes);
    // tanpa harga live untuk tickernya: kembali ke harian
    expect(Quote('AMD', [10, 11], const [], true).close, 11);
  });

  testWidgets('grafik 1D: bar IEX, rentang, label sumber; tab lain membuka lilin harian', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Api.client = MockClient((request) async {
      expect(request.url.path, '/stocks/NVDA/intraday');
      return http.Response(
          jsonEncode({
            'bars': [
              for (var i = 0; i < 10; i++)
                {'ts': DateTime.utc(2026, 12, 9, 14, 30).add(Duration(minutes: 5 * i)).toIso8601String(),
                 'open': 100.0 + i, 'high': 102.0 + i, 'low': 99.0 + i, 'close': 101.0 + i, 'volume': 1000 + i},
            ]
          }),
          200);
    });
    String? opened;
    final ranges = Future.value([
      {'level': 0.8, 'low': 95.0, 'high': 105.0, 'p0': 100.0, 'p0_day': '2026-12-08'},
      {'level': 0.95, 'low': 92.0, 'high': 108.0, 'p0': 100.0, 'p0_day': '2026-12-08'},
    ]);
    await tester.pumpWidget(wind_app(
        home: Scaffold(
            body: SingleChildScrollView(
                child: IntradayChart(ticker: 'NVDA', ranges: ranges, on_daily: (preset) => opened = preset)))));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('intraday-plot')), findsOneWidget);
    expect(find.textContaining('IEX 5-minute bars, last bar from 10:15 New York'), findsOneWidget);
    expect(find.textContaining('Likely range for the day: 80% \$95.00 – \$105.00, 95% \$92.00 – \$108.00'), findsOneWidget);
    expect(find.textContaining('Previous close') , findsNothing, reason: 'label acuan digambar di kanvas, bukan sebagai teks');
    expect(find.textContaining('measured from the previous close (\$100.00, 8 Dec)'), findsOneWidget);
    expect(find.textContaining('so far (provisional)'), findsOneWidget);
    await tester.tap(find.text('3M'));
    expect(opened, '3M');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  });

  test('latest_session hanya memuat hari New York terbaru, terurut', () {
    Bar at(DateTime ts) => Bar(ts, 1, 1, 1, 1, 1);
    final shown = latest_session([
      at(DateTime.utc(2026, 12, 8, 20, 55)),
      at(DateTime.utc(2026, 12, 9, 15, 0)),
      at(DateTime.utc(2026, 12, 9, 14, 30)),
    ]);
    expect(shown.map((bar) => bar.ts), [DateTime.utc(2026, 12, 9, 14, 30), DateTime.utc(2026, 12, 9, 15, 0)]);
    expect(latest_session(const []), isEmpty);
  });
}
