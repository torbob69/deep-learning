import 'package:material_ui/material_ui.dart';

import 'data/api.dart';
import 'features/headline_check.dart';
import 'features/learn.dart';
import 'features/movers.dart';
import 'features/news.dart';
import 'features/sectors.dart';
import 'features/simulator.dart';
import 'features/stock_detail.dart';
import 'features/stocks.dart';
import 'features/watchlist.dart';
import 'theme.dart';
import 'widgets/brand.dart';
import 'widgets/logo.dart';
import 'widgets/market.dart';
import 'widgets/search.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.load_client_id();
  runApp(const VoltyApp());
}

const destinations = [
  ('/', 'News'),
  ('/stocks', 'Markets'),
  ('/sectors', 'Sectors'),
  ('/movers', 'Movers'),
  ('/watchlist', 'Watchlist'),
  ('/simulator', 'Simulator'),
  ('/check', 'Check'),
  ('/learn', 'Learn'),
];

// menu yang muat di bar bawah HP; sisanya lewat laci "More"
const _phone_tabs = [0, 1, 3, 5];

class VoltyApp extends StatelessWidget {
  const VoltyApp({super.key, this.initial_route});

  final String? initial_route;

  static Route<void> route(RouteSettings settings) {
    final name = settings.name ?? '/';
    final detail = RegExp(r'^/stocks/([A-Za-z][A-Za-z.\-]{0,9})$').firstMatch(name);
    final (int tab, Widget page) = switch (name) {
      _ when detail != null => (1, StockDetailPage(detail.group(1)!.toUpperCase())),
      '/stocks' => (1, const StocksPage()),
      '/sectors' => (2, const SectorsPage()),
      '/movers' => (3, const MoversPage()),
      '/watchlist' => (4, const WatchlistPage()),
      '/simulator' => (5, const SimulatorPage()),
      '/check' => (6, const HeadlineCheckPage()),
      '/learn' => (7, const LearnPage()),
      _ => (0, const NewsPage()),
    };
    // halaman detail memudar masuk supaya logo bisa terbang dari daftar; pindah menu tetap instan
    final duration = detail == null ? Duration.zero : const Duration(milliseconds: 380);
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (_, _, _) => Shell(tab: tab, is_detail: detail != null, child: page),
      transitionsBuilder: (context, animation, _, child) => MediaQuery.disableAnimationsOf(context)
          ? child
          : FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutQuart), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'volty',
      debugShowCheckedModeBanner: false,
      theme: volty_theme(),
      initialRoute: initial_route,
      onGenerateRoute: route,
      onGenerateInitialRoutes: (name) => [route(RouteSettings(name: name))],
    );
  }
}

/// Sidebar + pencarian di layar lebar; bar bawah + laci di HP.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.tab, required this.child, this.is_detail = false});

  final int tab;
  final bool is_detail;
  final Widget child;

  void go(BuildContext context, int index) {
    Navigator.pushNamedAndRemoveUntil(context, destinations[index].$1, (_) => false);
  }

  void back(BuildContext context) => Navigator.canPop(context) ? Navigator.pop(context) : go(context, 1);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 700;

    // pita harga mengambang sebagai kaca; isi halaman menggulir di belakangnya
    final body = Stack(children: [
      Positioned.fill(
        child: SelectionArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(phone ? 16 : 24) + const EdgeInsets.only(top: ticker_height),
            child: Center(
              // dashboard memakai seluruh lebar, halaman lain dibatasi supaya enak dibaca
              child: ConstrainedBox(constraints: BoxConstraints(maxWidth: tab == 0 ? 1400 : 1160), child: child),
            ),
          ),
        ),
      ),
      const Positioned(top: 0, left: 0, right: 0, child: TickerTape()),
    ]);

    if (phone) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 56,
          automaticallyImplyLeading: false,
          leading: is_detail ? BackButton(onPressed: () => back(context)) : null,
          title: Text(destinations[tab].$2, style: Theme.of(context).textTheme.headlineSmall),
          actions: [
            IconButton(tooltip: 'Search stocks', icon: const Icon(Icons.search), onPressed: () => _search(context)),
          ],
        ),
        body: body,
        bottomNavigationBar: Material(
          color: surface,
          child: SafeArea(
            child: Row(children: [
              for (final index in _phone_tabs)
                Expanded(child: _bar_item(destinations[index].$2, index == tab, () => go(context, index))),
              Expanded(child: _bar_item('More', !_phone_tabs.contains(tab), () => _more(context))),
            ]),
          ),
        ),
      );
    }

    // seperti Railway: sidebar menyatu dengan latar, isi berada di panel bersudut bulat
    return Scaffold(
      backgroundColor: shell,
      body: SafeArea(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: width >= 1100 ? 212 : 152,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 18),
                    child: Tooltip(
                      message: 'Home',
                      child: Tappable(on_tap: () => go(context, 0), corner: 8, child: const AppMark()),
                    ),
                  ),
                ),
                for (var i = 0; i < destinations.length; i++) _item(context, i),
              ]),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(0, 8, 8, 8),
              // garis digambar di atas isi, supaya pita harga tidak menutupi sudutnya
              foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(panel_radius), border: Border.all(color: border)),
              decoration: BoxDecoration(color: shell, borderRadius: BorderRadius.circular(panel_radius)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                Container(
                  height: 68,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
                  child: Row(spacing: 12, children: [
                    if (is_detail) BackButton(onPressed: () => back(context)),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: const GlobalSearch(pages: destinations),
                      ),
                    ),
                  ]),
                ),
                Expanded(child: body),
              ]),
            ),
          ),
        ]),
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(spacing: 12, children: [
          Icon(destination_icons[index], size: 19, color: selected ? primary_strong : muted),
          Flexible(
            child: Text(destinations[index].$2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge!
                    .copyWith(color: selected ? primary_strong : muted, fontWeight: selected ? FontWeight.w500 : FontWeight.w400)),
          ),
        ]),
      ),
    );
  }

  Widget _bar_item(String label, bool selected, VoidCallback on_tap) {
    return Tappable(
      on_tap: on_tap,
      selected: selected,
      child: SizedBox(
        height: 56,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: TextStyle(
                    fontFamily: font_family,
                    fontSize: size_meta,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? primary_strong : ink)),
          ),
        ),
      ),
    );
  }

  void _search(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        alignment: Alignment.topCenter,
        content: SizedBox(
          width: 420,
          child: GlobalSearch(pages: destinations, autofocus: true, before_open: () => Navigator.of(dialog).pop()),
        ),
      ),
    );
  }

  void _more(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (var i = 0; i < destinations.length; i++)
            if (!_phone_tabs.contains(i))
              ListTile(
                selected: i == tab,
                title: Text(destinations[i].$2),
                onTap: () {
                  Navigator.pop(sheet);
                  go(context, i);
                },
              ),
        ]),
      ),
    );
  }
}
