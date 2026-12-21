
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../theme.dart';
import 'common.dart';
import 'glass.dart';
import 'logo.dart';
import 'solar_icon.dart';

/// Satu hasil pencarian: halaman, saham, atau berita hari ini.
class SearchHit {
  const SearchHit(this.group, this.title, this.detail, {this.route, this.url, this.ticker});

  final String group;
  final String title;
  final String detail;
  final String? route;
  final String? url;
  final String? ticker;
}

/// Movers sudah digabung ke Markets, jadi mencari "movers" menemukan Markets.
const page_aliases = {'Home': 'portfolio', 'Markets': 'movers gainers losers'};

/// Halaman dulu, lalu saham, lalu berita. Kosong = semua halaman.
List<SearchHit> search_hits(
  String query, {
  required List<(String, String)> pages,
  required List<dynamic> stocks,
  required List<dynamic> news,
}) {
  final needle = query.trim().toLowerCase();
  final hits = <SearchHit>[
    for (final (route, label) in pages)
      if ('${label.toLowerCase()} ${page_aliases[label] ?? ''}'.contains(needle)) SearchHit('Menu', label, 'Open page', route: route),
  ];
  if (needle.isEmpty) return hits;

  // ticker yang diawali kata kunci didahulukan
  final matches = [
    for (final stock in stocks)
      if ('${stock['ticker']} ${stock['name']} ${stock['sector']}'.toLowerCase().contains(needle)) stock,
  ];
  bool starts(dynamic stock) => (stock['ticker'] as String).toLowerCase().startsWith(needle);
  final ordered = [...matches.where(starts), ...matches.where((stock) => !starts(stock))];
  for (final stock in ordered.take(5)) {
    final ticker = stock['ticker'] as String;
    hits.add(SearchHit('Stocks', ticker, stock['name'] as String, route: '/stocks/$ticker', ticker: ticker));
  }

  var found = 0;
  for (final item in news) {
    final tickers = (item['tickers'] as List).cast<String>();
    if (!'${item['title']} ${tickers.join(' ')}'.toLowerCase().contains(needle)) continue;
    hits.add(SearchHit('News today', item['title'] as String, '${tickers.join(', ')}, ${item['source']}',
        url: item['url'] as String?, ticker: tickers.isEmpty ? null : tickers.first));
    if (++found == 4) break;
  }
  return hits;
}

/// Saran pencarian bisa menimpa iframe 3D; selama terbuka, iframe tidak boleh menelan klik.
final search_open = ValueNotifier(false);

class GlobalSearch extends StatefulWidget {
  const GlobalSearch({super.key, required this.pages, this.autofocus = false, this.before_open});

  final List<(String, String)> pages;
  final bool autofocus;

  /// Dipanggil sebelum membuka hasil, misalnya untuk menutup dialog di HP.
  final VoidCallback? before_open;

  @override
  State<GlobalSearch> createState() => _GlobalSearchState();
}

class _GlobalSearchState extends State<GlobalSearch> {
  final controller = TextEditingController();
  final focus = FocusNode();
  List<dynamic>? news;

  @override
  void initState() {
    super.initState();
    focus.addListener(() => search_open.value = focus.hasFocus);
  }

  @override
  void dispose() {
    // pindah halaman saat kotak masih fokus tidak boleh meninggalkan iframe terkunci
    if (focus.hasFocus) Future.microtask(() => search_open.value = false);
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<List<SearchHit>> options(TextEditingValue value) async {
    var stocks = const <dynamic>[];
    try {
      stocks = await Api.stocks();
      if (value.text.trim().isNotEmpty) news ??= (await Api.get('/news/today'))['items'] as List;
    } catch (_) {
      // pencarian halaman tetap jalan walau server tidak bisa dihubungi
    }
    stocks = [...stocks, ...await outside_core(value.text.trim(), stocks)];
    return search_hits(value.text, pages: widget.pages, stocks: stocks, news: news ?? const []);
  }

  /// Saham dan ETF di luar 50 inti dicari di server, karena daftarnya terlalu panjang untuk dimuat penuh.
  Future<List<dynamic>> outside_core(String text, List<dynamic> core) async {
    if (text.isEmpty || !RegExp(r"^[A-Za-z0-9 .&'\-]{1,40}$").hasMatch(text)) return const [];
    try {
      final data = await Api.get('/stocks/browse', {'q': text, 'page_size': '6'}) as Map<String, dynamic>;
      final known = {for (final stock in core) stock['ticker']};
      final found = [for (final item in data['items'] as List) if (!known.contains(item['ticker'])) item];
      for (final item in found) {
        Api.remember(item as Map<String, dynamic>);
      }
      return found;
    } catch (_) {
      return const [];
    }
  }

  void open(SearchHit hit) {
    final navigator = Navigator.of(context);
    final current = context;
    controller.clear();
    focus.unfocus();
    widget.before_open?.call();
    if (hit.url != null) {
      open_article(current, hit.url);
    } else {
      navigator.pushNamed(hit.route!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => RawAutocomplete<SearchHit>(
        textEditingController: controller,
        focusNode: focus,
        displayStringForOption: (hit) => hit.title,
        optionsBuilder: options,
        onSelected: open,
        fieldViewBuilder: (context, controller, focus, submit) => Semantics(
          label: 'Search',
          child: TextField(
            controller: controller,
            focusNode: focus,
            autofocus: widget.autofocus,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              filled: false,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16.5),
              border: search_border,
              enabledBorder: search_border,
              focusedBorder: search_focus_border,
              hintText: 'Search stocks, pages, or news',
              prefixIcon: const SolarIcon('magnifier', size: 18, color: muted),
            ),
          ),
        ),
        optionsViewBuilder: (context, on_selected, hits) => _panel(context, on_selected, hits.toList(), constraints.maxWidth),
      ),
    );
  }

  /// Panel saran pencarian.
  Widget _panel(BuildContext context, AutocompleteOnSelected<SearchHit> on_selected, List<SearchHit> hits, double width) {
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: WDiv(
        className: 'pt-1.5',
        child: GlassSurface(
              glass: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width, maxHeight: 420),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  itemCount: hits.length,
                  itemBuilder: (context, index) {
                    final hit = hits[index];
                    final new_group = index == 0 || hits[index - 1].group != hit.group;
                    return WDiv(className: 'flex flex-col items-stretch', children: [
                      if (new_group)
                        WDiv(
                          className: 'pl-3.5 pr-3.5 pt-2.5 pb-1',
                          child: WText(hit.group, className: 'text-meta font-medium text-muted'),
                        ),
                      InkWell(
                        onTap: () => on_selected(hit),
                        hoverColor: surface_violet,
                        child: WDiv(
                          className: index == highlighted ? 'bg-raised px-3.5 py-2' : 'px-3.5 py-2',
                          child: WDiv(className: 'flex flex-row items-center gap-2.5', children: [
                            if (hit.ticker != null) StockLogo(hit.ticker!, size: 26),
                            WDiv(
                              className: 'flex-1 flex flex-col items-start',
                              children: [
                                WText(hit.title, className: 'text-body font-medium text-ink line-clamp-2'),
                                WText(hit.detail, className: 'text-meta text-muted truncate'),
                              ],
                            ),
                            if (hit.url != null) const SolarIcon('square-arrow-right-up', size: 14, color: muted),
                          ]),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
      ),
    );
  }
}
