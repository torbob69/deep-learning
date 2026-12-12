import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import 'data/api.dart';
import 'data/auth.dart';
import 'features/headline_check.dart';
import 'features/home.dart';
import 'features/news.dart';
import 'features/sectors.dart';
import 'features/settings.dart';
import 'features/simulator.dart';
import 'features/stock_detail.dart';
import 'features/trade.dart';
import 'features/stocks.dart';
import 'features/watchlist.dart';
import 'theme.dart';
import 'widgets/account.dart';
import 'widgets/allocation_donut.dart' show load_allocation_view;
import 'widgets/brand.dart';
import 'widgets/common.dart';
import 'widgets/glass.dart';
import 'widgets/logo.dart';
import 'widgets/market.dart';
import 'widgets/order_ticket.dart';
import 'widgets/progressive_blur.dart';
import 'widgets/search.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.load_client_id();
  await Auth.instance.restore();
  await load_allocation_view();
  runApp(const VoltyApp());
}

const destinations = [
  ('/', 'Home'),
  ('/stocks', 'Markets'),
  ('/news', 'News'),
  ('/sectors', 'Sectors'),
  ('/watchlist', 'Watchlist'),
  ('/simulator', 'Simulator'),
  ('/check', 'Check'),
];

// Settings tidak ada di menu; dibuka lewat baris akun
const settings_tab = 7;
const _search_pages = [...destinations, ('/settings', 'Settings')];

// selama dialog cari terbuka, tombol cari di judul disembunyikan
final _searching = ValueNotifier(false);

// menu yang muat di bar bawah HP; sisanya lewat laci "More"
const _phone_tabs = [0, 1, 2, 5];

class VoltyApp extends StatelessWidget {
  const VoltyApp({super.key, this.initial_route});

  final String? initial_route;

  static Route<void> route(RouteSettings settings) {
    final name = settings.name ?? '/';
    // tautan lama ke Learn: isinya sekarang di Settings > About volty
    if (name == '/learn') return route(const RouteSettings(name: '/settings'));
    final detail = RegExp(r'^/stocks/([A-Za-z][A-Za-z.\-]{0,9})$').firstMatch(name);
    final (int tab, Widget page) = switch (name) {
      _ when detail != null => (1, StockDetailPage(detail.group(1)!.toUpperCase())),
      // Movers sudah digabung ke Markets
      '/trade' => (1, TradePage(args: settings.arguments as TradeArgs?)),
      '/sign-in' => (0, const SignInPage()),
      '/stocks' || '/movers' => (1, const StocksPage()),
      '/news' => (2, const NewsPage()),
      '/sectors' => (3, const SectorsPage()),
      '/watchlist' => (4, const WatchlistPage()),
      '/simulator' => (5, SimulatorPage(initial_holdings: settings.arguments as List<(String, double)>?)),
      '/check' => (6, const HeadlineCheckPage()),
      '/settings' => (settings_tab, const SettingsPage()),
      // /practice lama dan alamat tak dikenal membuka Beranda
      _ => (0, const HomePage()),
    };
    // semua perpindahan halaman instan
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => Shell(tab: tab, is_detail: detail != null || name == '/trade' || name == '/sign-in', hide_nav: detail != null, child: page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(
        title: 'volty',
        debugShowCheckedModeBanner: false,
        theme: volty_theme(),
        initialRoute: initial_route,
        onGenerateRoute: route,
        onGenerateInitialRoutes: (name) => [route(RouteSettings(name: name))],
      ),
    );
  }
}

/// Sidebar + pencarian di layar lebar; bar bawah + laci di HP.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.tab, required this.child, this.is_detail = false, this.hide_nav = false});

  final int tab;
  final bool is_detail;
  // halaman saham di HP: bar bawah diganti tombol Buy/Sell milik halaman itu
  final bool hide_nav;
  final Widget child;

  void go(BuildContext context, int index) {
    Navigator.pushNamedAndRemoveUntil(context, destinations[index].$1, (_) => false);
  }

  void back(BuildContext context) => Navigator.canPop(context) ? Navigator.pop(context) : go(context, 1);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 700;
    // Simulator di HP: adegan memenuhi layar tanpa jarak tepi dan diteruskan sampai di belakang bar
    final immersive = phone && tab == 5;

    // pita harga mengambang sebagai kaca; isi halaman menggulir di belakangnya
    final body = Stack(
      children: [
        Positioned.fill(
          child: SelectionArea(
            // Builder: di HP bar bawah menimpa isi, tingginya terbaca dari dalam Scaffold
            child: Builder(
              builder: (context) => SingleChildScrollView(
                padding: immersive
                    ? const EdgeInsets.only(top: ticker_height + 16)
                    : EdgeInsets.all(phone ? 16 : 24) +
                          EdgeInsets.only(top: ticker_height, bottom: phone ? MediaQuery.paddingOf(context).bottom : 0),
                child: Center(
                  // dashboard memakai seluruh lebar, halaman lain dibatasi supaya enak dibaca
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: tab == 0 ? 1400 : 1160),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
        const Positioned(top: 0, left: 0, right: 0, child: TickerTape()),
      ],
    );

    if (phone) {
      // tanpa bar atas: cari (dan kembali) menempel di judul halaman
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: TitleActions(
              search: ValueListenableBuilder<bool>(
                valueListenable: _searching,
                // ukurannya dipertahankan supaya judul tidak bergeser
                builder: (_, searching, button) =>
                    Visibility(visible: !searching, maintainSize: true, maintainAnimation: true, maintainState: true, child: button!),
                child: IconButton(tooltip: 'Search stocks', icon: const Icon(Icons.search), onPressed: () => _search(context)),
              ),
              back: is_detail ? BackButton(onPressed: () => back(context)) : null,
              child: body,
            ),
          ),
          // isi halaman lewat di belakang bar, jadi blur-nya punya sesuatu untuk diburamkan
          extendBody: true,
          bottomNavigationBar: hide_nav ? null : _GlassBar(
            child: WDiv(
              className: 'flex flex-row items-center axis-max',
              children: [
                for (final index in _phone_tabs)
                  Expanded(child: _bar_item(destinations[index].$2, destination_icons[index], index == tab, () => go(context, index))),
                Expanded(child: _bar_item('More', Icons.more_horiz, !_phone_tabs.contains(tab), () => _more(context))),
              ],
            ),
          ),
        ),
      );
    }

    // seperti Railway: sidebar menyatu dengan latar, isi berada di panel bersudut bulat
    return Scaffold(
      backgroundColor: shell,
      body: SafeArea(
        child: WDiv(
          className: 'flex flex-row items-stretch axis-max',
          children: [
            WDiv(
              className: width >= 1100 ? 'w-[212px]' : 'w-[152px]',
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
                      child: WDiv(
                        className: 'flex flex-col items-stretch gap-0.5 axis-max',
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: WDiv(
                              className: 'pl-1.5 pb-[18px]',
                              child: Tooltip(
                                message: 'Home',
                                child: Tappable(
                                  on_tap: () => go(context, 0),
                                  corner: 8,
                                  child: WDiv(
                                    className: 'flex flex-row items-center gap-2.5 axis-max',
                                    children: [
                                      const AppMark(),
                                      // wordmark: Inter Display cut (opsz 32), weight 380, tracking -3.0%; the bottom padding
                                      // lifts it so the x-height is centred on the mark
                                      const Flexible(
                                        child: Padding(
                                          padding: EdgeInsets.only(bottom: 3.5),
                                          child: Text(
                                            'volty',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: wordmark_style,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          for (var i = 0; i < destinations.length; i++) _item(context, i),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 16),
                    child: AccountItem(selected: tab == settings_tab),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                // garis digambar di atas isi, supaya pita harga tidak menutupi sudutnya
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(panel_radius),
                  border: Border.all(color: border),
                ),
                decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(panel_radius)),
                clipBehavior: Clip.antiAlias,
                child: WDiv(
                  className: 'flex flex-col axis-max',
                  children: [
                    WDiv(
                      className: 'h-[68px] px-5',
                      child: WDiv(
                        className: 'flex flex-row items-center gap-3',
                        children: [
                          if (is_detail) BackButton(onPressed: () => back(context)),
                          Flexible(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: const GlobalSearch(pages: _search_pages),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: body),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Item sidebar: ikon dan nama; yang aktif berwarna ungu dengan latar tipis.
  Widget _item(BuildContext context, int index) {
    final selected = index == tab;
    return Tappable(
      on_tap: () => go(context, index),
      selected: selected,
      color: selected ? surface : Colors.transparent,
      corner: 8,
      child: WDiv(
        className: 'px-3 py-[11px]',
        child: WDiv(
          className: 'flex flex-row items-center gap-3 axis-max',
          children: [
            Icon(destination_icons[index], size: 19, color: selected ? primary_strong : muted),
            Flexible(
              child: Text(
                destinations[index].$2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge!
                    .copyWith(color: selected ? Colors.white : muted, fontWeight: selected ? FontWeight.w500 : FontWeight.w400),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ikon saja; namanya tetap ada untuk pembaca layar dan tooltip.
  Widget _bar_item(String label, IconData icon, bool selected, VoidCallback on_tap) {
    return Tooltip(
      message: label,
      child: Tappable(
        on_tap: on_tap,
        selected: selected,
        child: WDiv(
          className: 'h-14',
          child: Icon(icon, size: 24, color: selected ? primary_strong : muted, semanticLabel: label),
        ),
      ),
    );
  }

  void _search(BuildContext context) {
    _searching.value = true;
    show_glass_dialog<void>(
      context,
      max_width: 468,
      alignment: Alignment.topCenter,
      builder: (dialog) => Padding(
        padding: const EdgeInsets.all(24),
        child: GlobalSearch(pages: _search_pages, autofocus: true, before_open: () => Navigator.of(dialog).pop()),
      ),
    ).whenComplete(() => _searching.value = false);
  }

  void _more(BuildContext context) {
    show_glass_sheet(
      context,
      builder: (sheet) => GlassSurface(
        corners: BorderRadius.vertical(top: Radius.circular(radius)),
        child: SafeArea(
          child: WDiv(
            className: 'flex flex-col items-center',
            children: [
              WDiv(className: 'w-8 h-1 my-2.5 bg-muted/60 rounded-[2px]'),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      if (!_phone_tabs.contains(i))
                        ListTile(
                          selected: i == tab,
                          selectedColor: primary_strong,
                          leading: Icon(destination_icons[i], size: 22),
                          title: Text(destinations[i].$2),
                          onTap: () {
                            Navigator.pop(sheet);
                            go(context, i);
                          },
                        ),
                    _more_account(context, sheet, tab),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Akun di laci "More" HP: Sign in atau foto + nama, dan gerigi ke Settings.
Widget _more_account(BuildContext context, BuildContext sheet, int tab) {
  void open(String route) {
    Navigator.pop(sheet);
    if (route == '/settings') {
      open_settings(context);
    } else {
      Navigator.pushNamed(context, route);
    }
  }

  return ValueListenableBuilder<AuthUser?>(
    valueListenable: Auth.instance.user,
    builder: (_, user, _) {
      final gear = IconButton(
        tooltip: 'Settings',
        icon: Icon(settings_icon, size: 22, color: tab == settings_tab ? primary_strong : muted),
        onPressed: () => open('/settings'),
      );
      if (user == null) {
        return ListTile(title: const Text('Sign in'), trailing: gear, onTap: () => open('/sign-in'));
      }
      return ListTile(
        selected: tab == settings_tab,
        selectedColor: primary_strong,
        leading: Avatar(user, size: 22),
        title: Text(user.display_name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: gear,
        onTap: () => open('/settings'),
      );
    },
  );
}

/// Bar bawah HP: blur yang menguat bertahap ke bawah, tepi atasnya memudar tanpa garis.
class _GlassBar extends StatelessWidget {
  const _GlassBar({required this.child});

  // daerah di atas ikon tempat blur mulai muncul
  static const fade = 48.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = fade + 56 + MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: ProgressiveBlur())),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.55, 1],
                    colors: [background.withValues(alpha: 0), background.withValues(alpha: 0.28), background.withValues(alpha: 0.55)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(child: child),
            ),
          ),
        ],
      ),
    );
  }
}
