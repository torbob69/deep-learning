import 'dart:convert';

import 'package:flutter/rendering.dart';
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
import 'package:volty_app/widgets/crying_bird.dart';
import 'package:volty_app/widgets/glass.dart';

import 'chart_test.dart' as chart;
import 'fake_auth.dart';
import 'trade_test.dart' as trade;
import 'package:volty_app/widgets/solar_icon.dart';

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
final save_button = find.widgetWithText(FilledButton, 'Save');
final delete_button = find.widgetWithText(FilledButton, 'Delete');

bool save_enabled(WidgetTester tester) => tester.widget<FilledButton>(save_button).onPressed != null;

Future<void> start_edit(WidgetTester tester) => trade.tap(tester, find.text('Username'));

Future<void> open_delete_dialog(WidgetTester tester) => trade.tap(tester, find.text('Delete account'));


final dialog_body = find.byType(GlassDialogBody);

Rect dialog_rect(WidgetTester tester, Finder finder) => tester.getRect(find.descendant(of: dialog_body, matching: finder).first);

Rect bird_rect(WidgetTester tester) =>
    tester.getRect(find.descendant(of: find.byType(CryingBird), matching: find.byType(CustomPaint)).first);

void expect_bird_above_form(WidgetTester tester) {
  final bird = bird_rect(tester);
  final title = dialog_rect(tester, find.text('Delete account'));
  final text = dialog_rect(tester, find.text('This erases your account and portfolio for good.'));
  final field = dialog_rect(tester, find.byType(TextField));
  for (final other in [title, text, field]) {
    expect(bird.overlaps(other), isFalse, reason: 'bird $bird overlaps $other');
  }
  expect(title.top - bird.bottom, greaterThanOrEqualTo(8));
  expect(tester.takeException(), isNull);
}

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
    expect(username_field, findsNothing);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('About volty'), findsOneWidget);
    expect(find.text('News sentiment'), findsNothing);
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
    expect(find.text('Username'), findsOneWidget);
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
    await start_edit(tester);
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
    expect(find.text('Username saved'), findsOneWidget);
    expect(username_field, findsNothing);
    expect(Auth.instance.user.value!.username, 'ana_trades');
    expect(find.text('ana_trades'), findsWidgets);
    expect(jsonDecode(store.value!)['user']['username'], 'ana_trades');

    serve({'PATCH /auth/me': (200, me_body(null))});
    await start_edit(tester);
    expect(save_enabled(tester), isFalse);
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
    await start_edit(tester);
    await tester.enterText(username_field, 'admin');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(find.text(username_rejected), findsOneWidget);
    expect(Auth.instance.user.value!.username, isNull);

    serve({'PATCH /auth/me': null});
    await tester.enterText(username_field, 'ana2');
    await chart.settle(tester);
    await trade.tap(tester, save_button);
    expect(find.textContaining('No connection'), findsOneWidget);
    expect(username_field, findsOneWidget);
    expect(Auth.instance.signed_in, isTrue);
    await chart.unmount(tester);
  });

  testWidgets('username 401: sesi lokal dihapus, Settings berganti ke ajakan masuk', (tester) async {
    serve({'PATCH /auth/me': (401, {'detail': 'login diperlukan'})});
    await open(tester, '/settings');
    await start_edit(tester);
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
    await trade.tap(tester, find.text('Sign out'));
    expect(auth_requests.single.url.path, '/auth/logout');
    expect(Auth.instance.user.value, isNull);
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('hapus akun dari Settings: 403 minta masuk ulang, 204 kembali ke Beranda', (tester) async {
    serve({'POST /auth/account/delete': (403, {'detail': 'login ulang diperlukan untuk menghapus akun'})});
    await open(tester, '/settings');
    await trade.tap(tester, find.text('Delete account'));
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await chart.settle(tester);
    await trade.tap(tester, delete_button);
    expect(find.textContaining('sign in again'), findsOneWidget);
    expect(Auth.instance.signed_in, isTrue);
    await trade.tap(tester, find.text('Cancel'));

    serve({'POST /auth/account/delete': (204, null)});
    await trade.tap(tester, find.text('Delete account'));
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await chart.settle(tester);
    await trade.tap(tester, delete_button);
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
    expect(username_field, findsNothing);
    expect(find.text('Sign out'), findsNothing);
    expect(find.text('Delete account'), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
    await trade.tap(tester, find.text('About volty'));
    await trade.tap(tester, find.text('Glossary'));
    expect(find.text('Limitations'), findsOneWidget);
    await chart.unmount(tester);
  });

  testWidgets('header: burung dan email dari akun, tanpa "Member since" karena data tanggal tidak ada', (tester) async {
    serve({});
    await open(tester, '/settings');
    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text('Ana Putri'), findsWidgets);
    expect(find.textContaining('Member since'), findsNothing);
    // the sidebar has a Calendar page now, so only this page is checked
    expect(find.descendant(of: find.byType(SettingsPage), matching: find.byWidgetPredicate((widget) => widget is SolarIcon && widget.name == 'calendar')), findsNothing);
    await chart.unmount(tester);
  });

  for (final size in [const Size(1280, 900), const Size(320, 640)]) {
    testWidgets('About: baris dengan versi membuka lembar, Glossary dan Close (${size.width.toInt()} px)', (tester) async {
      serve({});
      await open(tester, '/settings', size: size);
      expect(find.text('v$app_version'), findsOneWidget);
      await trade.tap(tester, find.text('About volty'));
      expect(find.text('volty'), findsWidgets);
      expect(find.byType(GlassSurface), findsOneWidget);
      expect(find.text('Glossary'), findsOneWidget);
      expect(find.text('Contact'), findsNothing);
      await trade.tap(tester, find.text('Glossary'));
      expect(find.text('Limitations'), findsOneWidget);
      await trade.tap(tester, find.text('Back'));
      expect(find.text('Glossary'), findsOneWidget);
      await trade.tap(tester, find.text('Close'));
      expect(find.text('Glossary'), findsNothing);
      expect(tester.takeException(), isNull);
      await chart.unmount(tester);
    });

    testWidgets('Settings, edit, dan dialog hapus tanpa overflow (${size.width.toInt()} px)', (tester) async {
      serve({});
      await open(tester, '/settings', size: size);
      await start_edit(tester);
      await tester.enterText(username_field, 'a');
      await chart.settle(tester);
      expect(find.text(username_help), findsOneWidget);
      await trade.tap(tester, find.text('Cancel'));
      await open_delete_dialog(tester);
      expect(find.byType(CryingBird), findsOneWidget);
      expect(tester.takeException(), isNull);
      await trade.tap(tester, find.text('Cancel'));
      expect(tester.takeException(), isNull);
      await chart.unmount(tester);
    });
  }

  testWidgets('dialog hapus: tombol Delete mati sampai DELETE diketik, burung berhenti saat dialog tutup', (tester) async {
    serve({});
    await open(tester, '/settings');
    await open_delete_dialog(tester);
    expect(find.text('This erases your account and portfolio for good.'), findsOneWidget);
    expect(find.descendant(of: find.byType(GlassSurface), matching: find.byType(CryingBird)), findsOneWidget);
    expect(tester.widget<FilledButton>(delete_button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'delete');
    await chart.settle(tester);
    expect(tester.widget<FilledButton>(delete_button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await chart.settle(tester);
    expect(tester.widget<FilledButton>(delete_button).onPressed, isNotNull);

    final bird = tester.state<CryingBirdState>(find.byType(CryingBird));
    expect(bird.ticker.isActive, isTrue);
    await trade.tap(tester, find.text('Cancel'));
    expect(find.byType(CryingBird), findsNothing);
    expect(Auth.instance.signed_in, isTrue);
    await chart.unmount(tester);
  });

  testWidgets('animasi dimatikan: burung menangis diam, tidak ada Ticker berjalan', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    serve({});
    await open(tester, '/settings');
    await open_delete_dialog(tester);
    final bird = tester.state<CryingBirdState>(find.byType(CryingBird));
    expect(bird.still, isTrue);
    expect(bird.ticker.isActive, isFalse);
    await trade.tap(tester, find.text('Cancel'));
    await chart.unmount(tester);
  });

  for (final width in [1280.0, 320.0]) {
    testWidgets('dialog hapus: burung di atas judul, teks, dan isian tanpa menimpa (${width.toInt()} px)', (tester) async {
      serve({});
      await open(tester, '/settings', size: Size(width, 900));
      await open_delete_dialog(tester);
      expect_bird_above_form(tester);
      final paint = tester.renderObject<RenderCustomPaint>(find.descendant(of: find.byType(CryingBird), matching: find.byType(CustomPaint)));
      expect(paint.size.width, lessThanOrEqualTo(112));
      expect(paint.size.width / paint.size.height, closeTo(205 / 160, 0.01));
      expect(paint, paints..clipRect(rect: Offset.zero & paint.size));
      await trade.tap(tester, find.text('Cancel'));
      await chart.unmount(tester);
    });
  }

  testWidgets('dialog hapus: burung tetap di atas isian saat papan ketik terbuka', (tester) async {
    serve({});
    await open(tester, '/settings', size: const Size(360, 700));
    await open_delete_dialog(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await chart.settle(tester);
    expect_bird_above_form(tester);
    expect(dialog_rect(tester, find.byType(TextField)).bottom, lessThanOrEqualTo(700 - 300));
    expect(tester.getRect(find.byType(GlassSurface).last).bottom, lessThanOrEqualTo(700 - 300));
    await trade.tap(tester, find.text('Cancel'));
    await chart.unmount(tester);
  });

  testWidgets('dialog hapus: layar pendek menggulir, tidak overflow, dan tombol tetap terlihat', (tester) async {
    serve({});
    await open(tester, '/settings', size: const Size(320, 300));
    await open_delete_dialog(tester);
    expect(tester.takeException(), isNull);
    final scroll = tester.state<ScrollableState>(find.descendant(of: dialog_body, matching: find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    expect(tester.getRect(delete_button).bottom, lessThanOrEqualTo(300));
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -400));
    await chart.settle(tester);
    expect(tester.takeException(), isNull);
    await trade.tap(tester, find.text('Cancel'));
    await chart.unmount(tester);
  });
}
