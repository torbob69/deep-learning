import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';

import 'chart_test.dart' as chart;
import 'fake_auth.dart';
import 'trade_test.dart' as trade;

final requests = <http.Request>[];

Map<String, dynamic> login_body(String claim) => {
      'token': 'new-token',
      'expires_at': '2027-01-09T00:00:00Z',
      'user': {'id': 'u1', 'email': 'ana@example.com', 'name': 'Ana Putri', 'picture': null},
      'claim': claim,
    };

/// Server palsu: [routes] per "METHOD /path" -> (status, body). Selain itu 200 {}.
void serve(Map<String, (int, Object?)> routes) {
  requests.clear();
  Api.client = MockClient((request) async {
    requests.add(request);
    final (status, body) = routes['${request.method} ${request.url.path}'] ?? (200, <String, dynamic>{});
    return http.Response(body == null ? '' : jsonEncode(body), status);
  });
}

/// Server palsu trade_test, ditambah /auth/google.
void serve_trade_with_login(String claim) {
  trade.serve();
  final inner = Api.client;
  Api.client = MockClient((request) async {
    if (request.url.path == '/auth/google') return http.Response(jsonEncode(login_body(claim)), 200);
    return http.Response.fromStream(await inner.send(request));
  });
}

http.Request only(String path) => requests.singleWhere((request) => request.url.path == path);

void main() {
  late MemoryTokenStore store;

  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    Auth.instance = signed_out_auth();
    store = Auth.instance.store as MemoryTokenStore;
  });

  group('Auth', () {
    test('masuk: kirim ID token dan X-Client-Id tanpa Bearer, simpan token, isi user, kembalikan klaim', () async {
      serve({'POST /auth/google': (200, login_body('claimed'))});
      final claim = await Auth.instance.sign_in_with_id_token('google-id-token', 'web');

      expect(claim, 'claimed');
      final sent = only('/auth/google');
      expect(jsonDecode(sent.body), {'id_token': 'google-id-token', 'platform': 'web'});
      expect(sent.headers['X-Client-Id'], Api.client_id);
      expect(sent.headers.containsKey('Authorization'), isFalse);
      expect(Auth.instance.token, 'new-token');
      expect(Auth.instance.user.value!.first_name, 'Ana');
      expect(jsonDecode(store.value!)['token'], 'new-token');

      await Api.get('/paper/account');
      expect(requests.last.headers['Authorization'], 'Bearer new-token');
    });

    test('ID token ditolak: pesan bahasa Inggris, sesi lama tidak dihapus', () async {
      Auth.instance.token = 'old-token';
      Auth.instance.user.value = test_user;
      serve({'POST /auth/google': (401, {'detail': 'token google tidak valid'})});
      await expectLater(
        Auth.instance.sign_in_with_id_token('bad', 'android'),
        throwsA(isA<ApiError>().having((error) => error.message, 'message', contains('Google sign-in'))),
      );
      expect(Auth.instance.token, 'old-token');
    });

    test('401 dengan Bearer menghapus sesi dan token tersimpan', () async {
      serve({'POST /auth/google': (200, login_body('created')), 'GET /paper/account': (401, {'detail': 'login diperlukan'})});
      await Auth.instance.sign_in_with_id_token('id', 'web');
      await expectLater(Api.get('/paper/account'), throwsA(isA<ApiError>()));
      await pumpEventQueue();
      expect(Auth.instance.token, isNull);
      expect(Auth.instance.user.value, isNull);
      expect(store.value, isNull);
    });

    test('401 tanpa Bearer (akun perangkat sudah diklaim) tidak mengubah apa pun', () async {
      serve({'GET /paper/account': (401, {'detail': 'login diperlukan'})});
      await expectLater(
        Api.get('/paper/account'),
        throwsA(isA<ApiError>().having((error) => error.message, 'message', 'Please sign in to continue.')),
      );
      expect(requests.single.headers.containsKey('Authorization'), isFalse);
    });

    test('keluar: POST /auth/logout dengan Bearer, sesi lokal dihapus walau server gagal', () async {
      serve({'POST /auth/google': (200, login_body('created')), 'POST /auth/logout': (500, {'detail': 'x'})});
      await Auth.instance.sign_in_with_id_token('id', 'web');
      await Auth.instance.sign_out();
      expect(only('/auth/logout').headers['Authorization'], 'Bearer new-token');
      expect(Auth.instance.user.value, isNull);
      expect(store.value, isNull);
    });

    test('hapus akun: 204 menghapus sesi; 403 menjelaskan harus masuk ulang dan sesi tetap', () async {
      serve({'POST /auth/google': (200, login_body('created')), 'POST /auth/account/delete': (204, null)});
      await Auth.instance.sign_in_with_id_token('id', 'web');
      await Auth.instance.delete_account();
      expect(jsonDecode(only('/auth/account/delete').body), {'confirm': 'DELETE'});
      expect(Auth.instance.user.value, isNull);

      serve({
        'POST /auth/google': (200, login_body('created')),
        'POST /auth/account/delete': (403, {'detail': 'login ulang diperlukan untuk menghapus akun'}),
      });
      await Auth.instance.sign_in_with_id_token('id', 'web');
      await expectLater(
        Auth.instance.delete_account(),
        throwsA(isA<ApiError>().having((error) => error.message, 'message', contains('sign in again'))),
      );
      expect(Auth.instance.user.value, isNotNull);
    });

    test('restore: sesi tersimpan langsung dipakai; tanpa jaringan tetap, 401 dari /auth/me menghapusnya', () async {
      store.value = jsonEncode({'token': 'saved', 'user': test_user.to_json()});
      Api.client = MockClient((_) async => throw Exception('offline'));
      await Auth.instance.restore();
      expect(Auth.instance.user.value!.email, 'ana@example.com');
      await pumpEventQueue();
      expect(Auth.instance.token, 'saved');

      serve({'GET /auth/me': (401, {'detail': 'login diperlukan'})});
      await Auth.instance.refresh();
      await pumpEventQueue();
      expect(Auth.instance.user.value, isNull);
      expect(store.value, isNull);
    });
  });

  group('gerbang trading', () {
    testWidgets('belum masuk: Buy membuka halaman masuk, bukan wizard; sesudah masuk wizard saham yang sama', (tester) async {
      serve_trade_with_login('claimed');
      await trade.open_stock(tester, const Size(1280, 900));
      await trade.tap(tester, trade.buy_button);

      expect(find.text('Sign in to trade'), findsOneWidget);
      expect(find.text('Practice with virtual money. Your current practice portfolio moves to your account.'), findsOneWidget);
      expect(find.byKey(const ValueKey('type-market')), findsNothing);
      expect(find.text('Order NVDA'), findsNothing);

      await tester.runAsync(() => Auth.instance.sign_in_with_id_token('id', 'web'));
      await chart.settle(tester);
      expect(find.text('Sign in to trade'), findsNothing);
      expect(find.text('Order NVDA'), findsOneWidget);
      expect(find.byKey(const ValueKey('type-market')), findsOneWidget);
      await chart.unmount(tester);
    });

    testWidgets('sudah masuk: Buy langsung membuka wizard', (tester) async {
      Auth.instance = signed_in_auth();
      trade.serve();
      await trade.open_stock(tester, const Size(1280, 900));
      await trade.tap(tester, trade.buy_button);
      expect(find.text('Sign in to trade'), findsNothing);
      expect(find.text('Order NVDA'), findsOneWidget);
      await chart.unmount(tester);
    });

    testWidgets('sidebar: "Sign in" saat belum masuk; nama dan gerigi ke Settings saat sudah', (tester) async {
      trade.serve();
      await trade.open_stock(tester, const Size(1280, 900));
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);

      Auth.instance.token = 'session-token';
      Auth.instance.user.value = test_user;
      await chart.settle(tester);
      expect(find.text('Sign in'), findsNothing);
      await trade.tap(tester, find.text('Ana Putri'));
      expect(find.text('About volty'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      await trade.tap(tester, find.text('Delete account...'));
      final delete = find.widgetWithText(FilledButton, 'Delete');
      expect(tester.widget<FilledButton>(delete).onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'DELETE');
      await chart.settle(tester);
      expect(tester.widget<FilledButton>(delete).onPressed, isNotNull);
      await trade.tap(tester, find.text('Cancel'));
      await chart.unmount(tester);
    });
  });
}
