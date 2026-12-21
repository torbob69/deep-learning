import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/market.dart';
import '../widgets/skeleton.dart';
import '../widgets/solar_icon.dart';

// urutan menurut skor sentimen; kuncinya dipakai filter_news
const sort_names = {'latest': 'Latest', 'low': 'Ascending', 'high': 'Descending'};

/// `sentiment` null berarti semua. Urutan 'latest' memakai urutan dari server.
List<dynamic> filter_news(List<dynamic> items, String? sentiment, String sort) {
  final matches = [
    for (final (index, item) in items.indexed)
      if (sentiment == null || item['label'] == sentiment) (index, item),
  ];
  if (sort != 'latest') {
    matches.sort((a, b) {
      final first = a.$2['score'] as num? ?? 0;
      final second = b.$2['score'] as num? ?? 0;
      final order = sort == 'high' ? second.compareTo(first) : first.compareTo(second);
      // List.sort tidak stabil: skor sama tetap yang terbaru dulu
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  }
  return [for (final match in matches) match.$2];
}

const _per_page = 20;

const _meta_class = 'font-sans text-meta font-normal leading-[18.85] text-muted';
const _heading_class = 'font-sans text-heading font-medium leading-[22.1] text-ink';

Widget _meta(String value) => WText(value, className: _meta_class, textStyle: TextStyle(letterSpacing: tracking(size_meta)));

String _iso(DateTime day) => day.toIso8601String().substring(0, 10);

/// Berita baru lewat WebSocket hanya mengubah hari sentimen yang sedang berjalan.
bool live_applies(String? picked, String? current_day) => picked == null || picked == current_day;

/// Nomor halaman yang ditampilkan: pertama, terakhir, dan tetangga halaman aktif; null berarti celah.
List<int?> page_numbers(int page, int pages) {
  final shown = <int>{1, pages, page - 1, page, page + 1}.where((number) => number >= 1 && number <= pages).toList()
    ..sort();
  final result = <int?>[];
  for (final number in shown) {
    if (result.isNotEmpty && number - result.last! > 1) result.add(null);
    result.add(number);
  }
  return result;
}

/// Halaman Berita: judul, lalu bagian berita satu hari sentimen. Grafik pasar ada di Beranda.
class NewsPage extends StatelessWidget {
  const NewsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      PageTitle('News'),
      NewsSection(),
    ]);
  }
}

/// Bar tanggal, peta sektor sebagai filter, lalu berita satu hari per halaman.
class NewsSection extends StatefulWidget {
  const NewsSection({super.key});

  @override
  State<NewsSection> createState() => _NewsSectionState();
}

class _NewsSectionState extends State<NewsSection> {
  StreamSubscription<dynamic>? subscription;
  var refresh = 0;
  // null = hari sentimen terbaru, ikut berganti sendiri
  String? picked;
  String? current_day;
  String? sector;
  String? sentiment;
  var sort = 'latest';
  var page = 0;
  final list_top = GlobalKey();
  final search_box = TextEditingController();
  Timer? debounce;
  // teks pencarian yang sedang berlaku (sudah lewat jeda dan minimal 2 huruf); null = tampilan per hari
  String? query;
  var search_page = 0;
  Map<String, dynamic>? results;
  Object? search_error;

  @override
  void initState() {
    super.initState();
    subscription = Api.events(['news', 'forecast']).listen((event) {
      if (event['type'] == 'forecast.updated') Api.clear_market_cache();
      // hari lama tidak berubah oleh berita baru
      if (live_applies(picked, current_day)) setState(() => refresh++);
    });
  }

  @override
  void dispose() {
    subscription?.cancel();
    debounce?.cancel();
    search_box.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> load_sectors() async {
    await Api.stocks();
    return await Api.get('/sectors/today') as Map<String, dynamic>;
  }

  Future<dynamic> load_news(String day) async {
    await Api.stocks();
    return Api.get('/news/today', {'day': day, 'sector': ?sector});
  }

  void on_search_text(String text) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () => apply_query(text));
  }

  void clear_search() {
    debounce?.cancel();
    search_box.clear();
    apply_query('');
  }

  void apply_query(String text) {
    final trimmed = text.trim();
    final next = trimmed.length >= 2 ? trimmed : null;
    if (next == query) return;
    setState(() {
      query = next;
      search_page = 0;
      results = null;
      search_error = null;
    });
    if (next != null) run_search();
  }

  Future<void> run_search() async {
    final asked = query!;
    setState(() => search_error = null);
    try {
      final data = await Api.search_news(asked, search_page + 1);
      // null: sudah ada pencarian yang lebih baru
      if (data == null || !mounted) return;
      setState(() => results = data);
    } catch (error) {
      if (mounted) setState(() => search_error = error);
    }
  }

  void change(VoidCallback update) => setState(() {
        update();
        page = 0;
      });

  void toggle(String name) => change(() => sector = sector == name ? null : name);

  void go_to_page(int next) {
    setState(() => page = next);
    scroll_to_list();
  }

  void scroll_to_list() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = list_top.currentContext;
      if (context != null) Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 200));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      _search_field(),
      if (query != null)
        _results(context, query!)
      else
        Loader<List<dynamic>>(refresh: refresh, load: Api.news_days, builder: _page, skeleton: Skeleton.block(200)),
    ]);
  }

  Widget _search_field() {
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: TextField(
          controller: search_box,
          onChanged: on_search_text,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            filled: false,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16.5),
            border: search_border,
            enabledBorder: search_border,
            focusedBorder: search_focus_border,
            hintText: 'Search news by ticker or headline',
            prefixIcon: const SolarIcon('magnifier', size: 20),
            suffixIcon: ListenableBuilder(
              listenable: search_box,
              builder: (context, _) => search_box.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(tooltip: 'Clear search', icon: const SolarIcon('close-circle', size: 18), onPressed: clear_search),
            ),
          ),
        ),
      ),
    );
  }

  void go_to_search_page(int next) {
    setState(() => search_page = next);
    run_search();
    scroll_to_list();
  }

  Widget _results(BuildContext context, String asked) {
    if (search_error != null) return ErrorBox(search_error!, on_retry: run_search);
    final data = results;
    if (data == null) return Skeleton.news();
    final total = data['total'] as int;
    final items = data['items'] as List;
    if (total == 0) return Text("No news matches '$asked'.");
    final pages = (total / _per_page).ceil();
    return Column(key: list_top, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      _meta("$total ${total == 1 ? 'result' : 'results'} for '$asked'"),
      NewsList(items, key: ValueKey('$asked $search_page')),
      if (pages > 1) _pager(search_page, pages, go_to_search_page),
    ]);
  }

  Widget _page(BuildContext context, List<dynamic> days) {
    if (days.isEmpty) return const Text('No news yet.');
    final names = [for (final entry in days) entry['day'] as String];
    current_day = names.first;
    final day = names.contains(picked) ? picked! : current_day!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
      _date_bar(context, names, day),
      // filter di atas dan hasilnya langsung di bawahnya, tanpa bolak-balik menggulir
      Loader<Map<String, dynamic>>(
          refresh: refresh, load: load_sectors, builder: (context, data) => _sectors(context, data, day),
          skeleton: Skeleton.block(200)),
      Loader<dynamic>(
        key: ValueKey('$day $sector'),
        refresh: refresh,
        load: () => load_news(day),
        builder: (context, data) => _headlines(context, data, day),
        skeleton: Skeleton.news(),
      ),
    ]);
  }

  void pick(String day) => change(() => picked = day);

  Future<void> open_calendar(List<String> names, String day) async {
    final available = names.toSet();
    final chosen = await show_glass_date_picker(
      context,
      initial_date: DateTime.parse(day),
      first_date: DateTime.parse(names.last),
      last_date: DateTime.parse(names.first),
      selectable_day_predicate: (date) => available.contains(_iso(date)),
      help_text: 'Pick a day with news',
    );
    if (chosen != null && mounted) pick(_iso(chosen));
  }

  Widget _date_bar(BuildContext context, List<String> names, String day) {
    final text = Theme.of(context).textTheme;
    final index = names.indexOf(day);
    final before = DateTime.parse(day).subtract(const Duration(days: 1));
    const compact = BoxConstraints.tightFor(width: 36, height: 36);
    final small = TextButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: text.labelMedium);
    return WDiv(className: 'flex flex-col items-start gap-0.5', children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        IconButton(
            tooltip: 'Previous day',
            iconSize: 18,
            constraints: compact,
            padding: EdgeInsets.zero,
            onPressed: index < names.length - 1 ? () => pick(names[index + 1]) : null,
            icon: const SolarIcon('alt-arrow-left')),
        TextButton.icon(
            style: small,
            onPressed: () => open_calendar(names, day),
            icon: const SolarIcon('calendar', size: 16),
            label: Text(date_label(day))),
        IconButton(
            tooltip: 'Next day',
            iconSize: 18,
            constraints: compact,
            padding: EdgeInsets.zero,
            onPressed: index > 0 ? () => pick(names[index - 1]) : null,
            icon: const SolarIcon('alt-arrow-right')),
        TextButton(style: small, onPressed: index > 0 ? () => pick(names.first) : null, child: const Text('Today')),
      ]),
      WDiv(
        className: 'pl-2',
        child: _meta('News from ${short_date(_iso(before))} 09:00 to ${short_date(day)} 09:00 New York'),
      ),
    ]);
  }

  Widget _sectors(BuildContext context, Map<String, dynamic> data, String day) {
    final sectors = data['sectors'] as List;
    if (sectors.isEmpty) return const SizedBox.shrink();
    // peta sektor hanya ada untuk hari terbaru; hari lain cukup pilihan sektor tanpa skor
    final has_scores = data['day'] == day || day == current_day;
    final names = {for (final stock in Api.directory.values) stock['sector'] as String}.toList()..sort();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      // judul dan tombol sama-sama setinggi 48, supaya judul tidak bergeser saat "show all" muncul
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          SizedBox(
            height: 48,
            child: Align(
              widthFactor: 1,
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Semantics(
                    header: true,
                    child: WText(has_scores ? 'Sector sentiment' : 'Sector',
                        className: _heading_class, textStyle: TextStyle(letterSpacing: tracking(size_heading)))),
                if (has_scores) _meta(short_date(data['day'] as String?)),
              ]),
            ),
          ),
          if (sector != null)
            SizedBox(
              height: 48,
              child: TextButton.icon(
                  onPressed: () => change(() => sector = null),
                  icon: const SolarIcon('close-circle', size: 18),
                  label: Text('Show all, $sector')),
            ),
        ],
      ),
      if (has_scores)
        SectorHeatmap(sectors, selected: sector, on_select: toggle, compact: true)
      else
        TabsEdge(
          child: Wrap(children: [
            for (final name in names) TextTab(short_sector(name), selected: sector == name, on_tap: () => toggle(name)),
          ]),
        ),
    ]);
  }

  Widget _headlines(BuildContext context, dynamic data, String day) {
    final items = data['items'] as List;
    final matches = filter_news(items, sentiment, sort);
    final pages = max(1, (matches.length / _per_page).ceil());
    final current = min(page, pages - 1);
    final first = current * _per_page;
    final shown = matches.skip(first).take(_per_page).toList();
    return Column(key: list_top, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Tooltip(
        message: 'Sentiment day ${date_label(data['sentiment_day'] as String?)}',
        child: _meta('Updated ${time_wib(data['updated_at'] as String?)}'),
      ),
      WDiv(className: 'h-1'),
      if (items.isNotEmpty) _controls(),
      if (items.isEmpty)
        WDiv(
          className: 'py-4',
          child: Text('No news for this day${sector == null ? '' : ' in $sector'}.'),
        )
      else if (matches.isEmpty)
        WDiv(
          className: 'py-4 flex flex-col items-start gap-1',
          children: [
            Text('No $sentiment headlines${sector == null ? '' : ' in $sector'} for this day.'),
            TextButton(onPressed: () => change(() => sentiment = null), child: const Text('Show all sentiments')),
          ],
        )
      else ...[
        WDiv(
          className: 'pt-2',
          child: _meta('Showing ${first + 1}-${first + shown.length} of ${matches.length}'),
        ),
        NewsList(shown,
            key: ValueKey('$day $sector $sentiment $sort $current'), feature_first: sort == 'latest' && current == 0),
        if (pages > 1) _pager(current, pages, go_to_page),
      ],
    ]);
  }

  Widget _pager(int current, int pages, ValueChanged<int> on_page) {
    return WDiv(
      className: 'pt-2',
      child: WDiv(className: 'flex flex-col items-center gap-1', children: [
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          TextButton.icon(
              onPressed: current > 0 ? () => on_page(current - 1) : null,
              icon: const SolarIcon('alt-arrow-left', size: 18),
              label: const Text('Previous')),
          for (final number in page_numbers(current + 1, pages))
            if (number == null)
              WDiv(className: 'px-1', child: const Text('…'))
            else
              TextTab('$number', selected: number == current + 1, on_tap: () => on_page(number - 1)),
          TextButton.icon(
              onPressed: current < pages - 1 ? () => on_page(current + 1) : null,
              iconAlignment: IconAlignment.end,
              icon: const SolarIcon('alt-arrow-right', size: 18),
              label: const Text('Next')),
        ]),
        _meta('Page ${current + 1} of $pages'),
      ]),
    );
  }

  Widget _controls() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Semantics(
          container: true,
          label: 'Filter by sentiment',
          child: TabsEdge(
            child: Wrap(children: [
              for (final option in [null, 'positive', 'neutral', 'negative'])
                TextTab(option == null ? 'All' : sentiment_labels[option]!,
                    selected: sentiment == option, on_tap: () => change(() => sentiment = option)),
            ]),
          ),
        ),
        GlassMenuButton(
          items: (close) => [
            for (final entry in sort_names.entries)
              GlassMenuItem(entry.value, selected: sort == entry.key, on_tap: () {
                change(() => sort = entry.key);
                close();
              }),
          ],
          button: (context, toggle) => TextButton.icon(
              onPressed: toggle,
              iconAlignment: IconAlignment.end,
              icon: const SolarIcon('alt-arrow-down', size: 18),
              label: Text('Sort: ${sort_names[sort]}')),
        ),
      ],
    );
  }
}
