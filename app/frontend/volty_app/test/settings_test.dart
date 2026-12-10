import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/data/auth.dart';
import 'package:volty_app/data/live.dart';
import 'package:volty_app/features/settings.dart';
import 'package:volty_app/main.dart';

import 'chart_test.dart' as chart;
import 'fake_auth.dart';
import 'trade_test.dart' as trade;

final auth_requests = <http.Request>[];

Map<String, dynamic> me_body(String? username) => {
      'user': {
        'id': 'u1',
        'email': 'ana@example.com',
        'name': username ?? 'Ana Putri',
        'picture': null,
        'username': username,
      },
      'expires_at': '2027-01-09T00:00:00Z',
    };

/// Server palsu trade_test, ditambah rute /auth/... dari [routes]. Nilai null berarti jaringan putus.
void serve(Map<String, (int, Object?)?> routes) {
  trade.serve();
  final inner = Api.client;
  auth_requests.clear();
  Api.client = MockClient((request) async {
    final key = '${request.method} ${request.url.path}';
    if (routes.containsKey(key)) {
      auth_requests.add(request);
      final answer = routes[key];
      if (answer == null) throw http.ClientException('offline');
      final (status, body) = answer;
      return http.Response(body == null ? '' : jsonEncode(body), status);
    }
    return http.Response.fromStream(await inner.send(request));
  });
}

Future<void> open(WidgetTester tester, String route, {Size size = const Size(1280, 900)}) async {
  chart.screen(tester, size);
  await tester.pumpWidget(VoltyApp(initial_route: route));
  await chart.settle(tester);
}

final username_field = find.byKey(const ValueKey('username'));
final save_button = find.widgetWithText(TextButton, 'Save');

bool save_enabled(WidgetTester tester) => tester.widget<TextButton>(save_button).onPressed != null;

void main() {
  late MemoryTokenStore store;

  setUp(() {
    Api.reset_cache();
    SharedPreferences.setMockInitialValues({});
    Api.watchlist.value = [];
    Api.client_id = 'abcdef0123456789abcdef0123456789';
    LivePrices.quotes.value = {};
    Auth.instance = signed_in_auth();
    store = Auth.instance.store as MemoryTokenStore;
  });

  test('username: kosong sah, 2 sampai 24 huruf, angka, spasi, . _ -', () {
    expect(valid_username(''), isTrue);
    expect(valid_username('ana_putri.99'), isTrue);
    expect(valid_username('Ana Putri-2'), isTrue);
    expect(valid_username('a'), isFalse);
    expect(valid_username('a' * 25), isFalse);
    expect(valid_username('ana@home'), isFalse);
  });

  testWidgets('sidebar tanpa Learn; gerigi membuka Settings tanpa menyorot menu', (tester) async {
    serve({});
    await open(tester, '/stocks');
    expect(find.text('Learn'), findsNothing);
    expect(find.text('Ana Putri'), findsOneWidget);
    await trade.tap(tester, find.byTooltip('Settings'));
    expect(tester.widget<Shell>(find.byType(Shell)).tab, settings_tab);
    expect(find.text('Settings'), findsOneWidget);
    expect(username_field, findsOneWidget);
    expect(find.text('About volty'), findsOneWidget);
    expect(find.text('News sentiment'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('HP: laci More tanpa Learn, baris akun dengan gerigi membuka Settings', (tester) async {
    serve({});
    await open(tester, '/', size: const Size(390, 844));
    await tester.tap(find.byTooltip('More'));
    await chart.settle(tester);
    expect(find.text('Learn'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Ana Putri'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await chart.settle(tester);
    expect(tester.widget<Shell>(find.byType(Shell)).tab, settings_tab);
    expect(username_field, findsOneWidget);
    expect(tester.takeException(), isNull);
    await chart.unmount(tester);
  });

  testWidgets('/learn dialihkan ke Settings', (tester) async {
    serve({});
    await open(tester, '/learn');
    expect(tester.widget<Shell>(find.byType(Shell)).tab, settings_tab);
    expect(ModalRoute.of(tester.element(find.text('About volty')))!.settings.name, '/settings');
    await chart.unmount(tester);
  });

  testWidgets('username tersimpan: PATCH /auth/me dengan Bearer, "Saved", sidebar langsung berganti', (tester) async {
    serve({'PATCH /auth/me': (200, me_body('ana_trades'))});
    await open(tester, '/settings');
    expect(save_enabled(tester), isFalse);
    await tester.enterText(username_field, 'a');
    await chart.settle(tester);
    expect(save_enabled(tester), isFalse);
    await tester.enterText(username_field, ' ana_trades ');
    await chart.settle(tester);
    expect(save_enabled(tester), isTrue);
    await trade.tap(tester, save_button);

    final sent = auth_requests.single;
    expect(jsonDecode(sent.body), {'username': 'ana_trades'});
    expect(sent.headers['Authorization'], 'Bearer session-token');
    expect(find.text('Saved'), findsOneWidget);
    expect(Auth.instance.user.value!.username, 'ana_trades');
    expect(find.text('ana_trades'), findsWidgets);
    expect(jsonDecode(store.value!)['user']['username'], 'ana_trades');
    expect(save_enabled(tester), isFalse);

    serve({'PATCH /auth/me': (200, me_body(null))});
    await tester.enterText(username_field, '');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(jsonDecode(auth_requests.single.body), {'username': ''});
    expect(Auth.instance.user.value!.display_name, 'Ana Putri');
    await chart.unmount(tester);
  });

  testWidgets('username ditolak (422) dan jaringan putus: pesan di bawah isian, sesi tetap', (tester) async {
    serve({'PATCH /auth/me': (422, {'detail': 'nama pengguna tidak valid'})});
    await open(tester, '/settings');
    await tester.enterText(username_field, 'admin');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(find.text(username_rejected), findsOneWidget);
    expect(Auth.instance.user.value!.username, isNull);

    serve({'PATCH /auth/me': null});
    await tester.enterText(username_field, 'ana2');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(find.textContaining('reach the server'), findsOneWidget);
    expect(Auth.instance.signed_in, isTrue);
    await chart.unmount(tester);
  });

  testWidgets('username 401: sesi lokal dihapus, Settings berganti ke ajakan masuk', (tester) async {
    serve({'PATCH /auth/me': (401, {'detail': 'login diperlukan'})});
    await open(tester, '/settings');
    await tester.enterText(username_field, 'ana2');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(Auth.instance.user.value, isNull);
    expect(store.value, isNull);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('About volty'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('Sign out dari Settings', (tester) async {
    serve({'POST /auth/logout': (200, {})});
    await open(tester, '/settings');
    await trade.tap(tester, find.widgetWithText(TextButton, 'Sign out'));
    expect(auth_requests.single.url.path, '/auth/logout');
    expect(Auth.instance.user.value, isNull);
    expect(find.text('Signed out.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('hapus akun dari Settings: 403 minta masuk ulang, 204 kembali ke Beranda', (tester) async {
    serve({'POST /auth/account/delete': (403, {'detail': 'login ulang diperlukan untuk menghapus akun'})});
    await open(tester, '/settings');
    await trade.tap(tester, find.text('Delete account...'));
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await chart.settle(tester);
    await trade.tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.textContaining('sign in again'), findsOneWidget);
    expect(Auth.instance.signed_in, isTrue);
    await trade.tap(tester, find.text('Cancel'));

    serve({'POST /auth/account/delete': (204, null)});
    await trade.tap(tester, find.text('Delete account...'));
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await chart.settle(tester);
    await trade.tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(jsonDecode(auth_requests.single.body), {'confirm': 'DELETE'});
    expect(Auth.instance.user.value, isNull);
    expect(tester.widget<Shell>(find.byType(Shell)).tab, 0);
    expect(find.text('Your account was deleted.'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('belum masuk: Settings berisi ajakan masuk dan About, tanpa sesi atau hapus akun', (tester) async {
    Auth.instance = signed_out_auth();
    serve({});
    await open(tester, '/settings');
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('About volty'), findsOneWidget);
    expect(find.text('Limitations'), findsOneWidget);
    expect(username_field, findsNothing);
    expect(find.text('Sign out'), findsNothing);
    expect(find.text('Delete account...'), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
    await chart.unmount(tester);
  });
}
