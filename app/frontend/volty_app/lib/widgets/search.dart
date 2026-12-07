import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../theme.dart';
import 'common.dart';
import 'logo.dart';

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
      if (label.toLowerCase().contains(needle)) SearchHit('Menu', label, 'Open page', route: route),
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
    hits.add(SearchHit('News today', item['title'] as String, '${tickers.join(', ')} · ${item['source']}',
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
    return search_hits(value.text, pages: widget.pages, stocks: stocks, news: news ?? const []);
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
            decoration: const InputDecoration(
              hintText: 'Search stocks, pages, or news',
              prefixIcon: Icon(Icons.search, size: 18, color: muted),
            ),
          ),
        ),
        optionsViewBuilder: (context, on_selected, hits) => _panel(context, on_selected, hits.toList(), constraints.maxWidth),
      ),
    );
  }

  /// Panel kaca: latar halaman terlihat buram di belakang saran.
  Widget _panel(BuildContext context, AutocompleteOnSelected<SearchHit> on_selected, List<SearchHit> hits, double width) {
    final text = Theme.of(context).textTheme;
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Material(
              color: surface.withValues(alpha: 0.62),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width, maxHeight: 420),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  itemCount: hits.length,
                  itemBuilder: (context, index) {
                    final hit = hits[index];
                    final new_group = index == 0 || hits[index - 1].group != hit.group;
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (new_group)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                          child: Text(hit.group, style: text.labelSmall),
                        ),
                      InkWell(
                        onTap: () => on_selected(hit),
                        hoverColor: Colors.white10,
                        child: Container(
                          color: index == highlighted ? Colors.white10 : null,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(spacing: 10, children: [
                            if (hit.ticker != null) StockLogo(hit.ticker!, size: 26),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(hit.title, style: text.labelLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                                Text(hit.detail, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ]),
                            ),
                            if (hit.url != null) const Icon(Icons.open_in_new, size: 14, color: muted),
                          ]),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
