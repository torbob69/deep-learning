import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import 'glass.dart';
import 'logo.dart';
import 'motion.dart';
import 'skeleton.dart';
import 'volty_error.dart';
import 'solar_icon.dart';

/// Tombol yang di HP menempel pada judul halaman (HP tidak punya bar atas).
class TitleActions extends InheritedWidget {
  const TitleActions({super.key, required this.search, this.back, required super.child});

  final Widget search;

  /// Hanya di halaman detail.
  final Widget? back;

  static TitleActions? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TitleActions>();

  @override
  bool updateShouldNotify(TitleActions old) => search != old.search || back != old.back;
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(header: true, child: Text(title, style: display_style(size_hero, weight: title_weight)));
    final actions = TitleActions.of(context);
    if (actions == null) return heading;
    return WDiv(className: 'flex flex-row items-center gap-2 axis-max', children: [Expanded(child: heading), actions.search]);
  }
}

/// Label tetap di atas isian, bukan label mengambang.
class Field extends StatelessWidget {
  const Field(this.label, {super.key, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => WDiv(className: 'flex flex-col items-stretch gap-1.5 axis-max', children: [
        ExcludeSemantics(child: Text(label, style: Theme.of(context).textTheme.labelSmall)),
        Semantics(label: label, child: child),
      ]);
}

/// Bagian datar: tanpa kartu, hanya garis pemisah di atas judul.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.title, this.subtitle});

  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: WDiv(
        className: 'w-full pt-3 pb-2 flex flex-col items-start axis-max',
        children: [
          if (title != null) Semantics(header: true, child: Text(title!, style: text.titleLarge)),
          if (subtitle != null) WDiv(className: 'pt-1', child: Text(subtitle!, style: text.bodySmall)),
          if (title != null || subtitle != null) WDiv(className: 'h-3.5'),
          child,
        ],
      ),
    );
  }
}

/// Pilihan berupa teks saja; yang aktif berwarna ungu dan lebih tebal.
class TextTab extends StatelessWidget {
  const TextTab(this.label, {super.key, required this.selected, required this.on_tap, this.size, this.min_height = 0});

  final String label;
  final bool selected;
  final VoidCallback on_tap;
  final double? size;
  final double min_height;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelLarge!;
    final sized = size == null ? base : base.copyWith(fontSize: size, letterSpacing: tracking(size!));
    final padded = WDiv(
      className: 'px-2.5 py-3',
      child: AnimatedDefaultTextStyle(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
          style: sized.copyWith(color: selected ? primary_strong : muted, fontWeight: selected ? FontWeight.w500 : FontWeight.w400),
          child: Text(label)),
    );
    return Tappable(
      on_tap: on_tap,
      selected: selected,
      child: min_height > 0
          ? ConstrainedBox(constraints: BoxConstraints(minHeight: min_height), child: Center(widthFactor: 1, child: padded))
          : padded,
    );
  }
}

/// Teks tab sejajar dengan judul dan isi di bawahnya; hanya latar hover yang keluar dari tepi (DESIGN.md).
class TabsEdge extends StatelessWidget {
  const TabsEdge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(offset: const Offset(-10, 0), child: child);
}

/// Dua kolom di layar lebar, satu kolom di HP.
class Columns extends StatelessWidget {
  const Columns({super.key, required this.left, required this.right, this.left_flex = 1, this.right_flex = 1});

  final int left_flex;
  final int right_flex;

  final List<Widget> left;
  final List<Widget> right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      Widget column(List<Widget> children) =>
          WDiv(className: 'flex flex-col items-stretch gap-4 axis-max', children: children);
      if (constraints.maxWidth < 780) return column([...left, ...right]);
      return WDiv(className: 'flex flex-row items-start gap-4 axis-max', children: [
        Expanded(flex: left_flex, child: column(left)),
        Expanded(flex: right_flex, child: column(right)),
      ]);
    });
  }
}

/// Deretan filter: digeser di HP, membungkus di layar lebar (mouse tidak bisa menggeser ke samping).
class FilterStrip extends StatelessWidget {
  const FilterStrip(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 700) return TabsEdge(child: WDiv(className: 'wrap gap-2', children: children));
    return TabsEdge(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(spacing: 8, children: children)));
  }
}

const sentiment_labels = {'positive': 'Positive', 'neutral': 'Neutral', 'negative': 'Negative', 'no_news': 'No news'};

/// Warna teks per sentimen, sama dengan warna harga naik dan turun.
Color sentiment_color(String? label) => switch (label) {
      'positive' => gain_text,
      'negative' => loss_text,
      _ => ink,
    };

/// Arah selalu ditandai panah dan teks, bukan hanya warna.
class SentimentText extends StatelessWidget {
  const SentimentText(this.label, {super.key, this.value});

  final String label;
  final num? value;

  /// Dengan nilai: skor bertanda saja (kata sentimennya di tooltip). Tanpa nilai: katanya.
  @override
  Widget build(BuildContext context) {
    final name = sentiment_labels[label] ?? label;
    final shows_score = value != null && label != 'no_news';
    final text = Text(shows_score ? score(value!) : name,
        semanticsLabel: shows_score ? '$name, score ${score(value!)}' : null,
        style: Theme.of(context).textTheme.labelLarge!.copyWith(
            fontFeatures: tabular, fontWeight: FontWeight.w500, color: label == 'no_news' ? muted : sentiment_color(label)));
    if (!shows_score) return text;
    return Tooltip(message: '$name, model score from −1 to +1', child: text);
  }
}

/// Perubahan harga: panah + angka, hijau saat naik, merah saat turun (DESIGN.md).
class ChangeText extends StatelessWidget {
  const ChangeText(this.change, {super.key, this.size = size_body});

  final num change;
  final double size;

  @override
  Widget build(BuildContext context) {
    final up = change >= 0;
    return Text('${up ? '↑' : '↓'} ${percent(change.abs(), 2)}',
        style: display_style(size, color: up ? gain_text : loss_text));
  }
}

class Metric extends StatelessWidget {
  const Metric(this.label, this.value, {super.key, this.note, this.color = ink});

  final String label;
  final String value;
  final String? note;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return WDiv(className: 'flex flex-col items-start', children: [
      Text(label, style: text.bodySmall),
      Text(value, style: display_style(size_title, color: color)),
      if (note != null) Text(note!, style: text.bodySmall),
    ]);
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox(this.error, {super.key, this.on_retry, this.compact});

  final Object error;
  final VoidCallback? on_retry;
  final bool? compact;

  bool get is_network_error => error is ApiError && (error as ApiError).status == null && error.toString().startsWith('No connection');

  String get readable_message {
    final text = error.toString().replaceFirst(RegExp(r'^\w*(Exception|Error):\s*'), '');
    return text.isEmpty ? 'Please try again in a moment.' : text;
  }

  @override
  Widget build(BuildContext context) {
    final is_compact = compact ?? on_retry == null;
    final network = is_network_error;
    final message = network && !is_compact ? 'A bird got tangled in the cable.' : readable_message;
    return Semantics(
      liveRegion: true,
      child: VoltyError(
        title: network ? 'Connection lost' : 'Something went wrong',
        message: message,
        on_retry: on_retry,
        compact: is_compact,
      ),
    );
  }
}

/// Memuat data, tampilkan kerangka / error / isi. Ganti `key` untuk memuat ulang dari nol.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.refresh = 0, this.skeleton});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// Bentuk kerangka selagi dimuat; standarnya beberapa baris teks.
  final Widget? skeleton;

  /// Naikkan untuk memuat ulang tanpa menghilangkan isi yang sedang tampil.
  final int refresh;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> future = widget.load();

  @override
  void didUpdateWidget(Loader<T> old) {
    super.didUpdateWidget(old);
    if (old.refresh != widget.refresh) future = widget.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorBox(snapshot.error!, on_retry: () {
            setState(() {
              future = widget.load();
            });
          });
        }
        if (!snapshot.hasData) {
          return WDiv(className: 'py-2', child: widget.skeleton ?? Skeleton.lines());
        }
        return FadeIn(child: widget.builder(context, snapshot.data as T));
      },
    );
  }
}

/// URL berasal dari penyedia berita: hanya http(s) yang boleh dibuka.
Future<void> open_article(BuildContext context, String? url) async {
  final uri = Uri.tryParse(url ?? '');
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) return;
  final messenger = ScaffoldMessenger.of(context);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    show_toast(messenger, 'Couldn’t open the link.');
  }
}

class NewsList extends StatefulWidget {
  const NewsList(this.items, {super.key, this.feature_first = false});

  final List<dynamic> items;
  final bool feature_first;

  @override
  State<NewsList> createState() => _NewsListState();
}

class _NewsListState extends State<NewsList> {
  var shown = 20;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const Text('No news for this selection yet.');
    return WDiv(className: 'flex flex-col items-start axis-max', children: [
      for (final (index, item) in widget.items.take(shown).indexed) ...[
        _NewsTile(item as Map<String, dynamic>, key: ValueKey(item['id']), featured: widget.feature_first && index == 0),
      ],
      if (widget.items.length > shown)
        TextButton(
            onPressed: () => setState(() => shown += 20),
            child: Text('Show more (${widget.items.length - shown} left)')),
    ]);
  }
}

class _NewsTile extends StatelessWidget {
  const _NewsTile(this.item, {super.key, this.featured = false});

  final Map<String, dynamic> item;
  final bool featured;

  Future<void> report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final label = await show_glass_dialog<String>(
      context,
      max_width: 400,
      builder: (context) => GlassDialogBody(
        title: 'Labelled ${sentiment_labels[item['label']] ?? item['label']}. What should it be?',
        content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final option in ['positive', 'neutral', 'negative'])
            if (option != item['label'])
              InkWell(
                  onTap: () => Navigator.pop(context, option),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(sentiment_labels[option]!, style: Theme.of(context).textTheme.bodyLarge))),
        ]),
      ),
    );
    if (label == null) return;
    try {
      await Api.post('/feedback/label', {'headline_id': item['id'], 'user_label': label, 'client_id': Api.client_id});
      show_toast(messenger, 'Thanks, your feedback was saved.');
    } catch (error) {
      show_toast(messenger, error.toString());
    }
  }

  /// Dua baris saja: siapa, kapan, dan sentimennya; lalu judul. Sisanya ada di tooltip.
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tickers = (item['tickers'] as List).cast<String>();
    final lead = tickers.first;
    void open_stock(String ticker) => Navigator.pushNamed(context, '/stocks/$ticker');
    final company = Api.directory[lead]?['name'] as String? ?? lead;
    final label_name = sentiment_labels[item['label']] ?? '${item['label']}';
    final tone = sentiment_color(item['label'] as String?);

    final post = WDiv(className: 'flex flex-row items-start gap-3 axis-max', children: [
      Tooltip(
        message: company,
        child: Tappable(on_tap: () => open_stock(lead), corner: 20, child: StockLogo(lead, size: 40)),
      ),
      Expanded(
        child: WDiv(className: 'flex flex-col items-start axis-max', children: [
          WDiv(className: 'flex flex-row items-center gap-2 axis-max', children: [
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final ticker in tickers)
                  Tappable(
                    on_tap: () => open_stock(ticker),
                    child: Text('\$$ticker', style: text.labelMedium!.copyWith(color: ticker == lead ? ink : muted)),
                  ),
                Text(time_wib(item['published_at'] as String?).replaceAll(' WIB', ''), style: text.bodySmall),
                // tanda +/− pada skor membawa arah tanpa bergantung warna
                Tooltip(
                  message: '$label_name, model score from −1 to +1',
                  child: Text(score(item['score'] as num? ?? 0),
                      semanticsLabel: '$label_name, score ${score(item['score'] as num? ?? 0)}',
                      style: text.labelMedium!.copyWith(fontFeatures: tabular, fontWeight: FontWeight.w500, color: tone)),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Wrong label?',
              iconSize: 16,
              color: muted,
              visualDensity: VisualDensity.compact,
              icon: const SolarIcon('flag'),
              onPressed: () => report(context),
            ),
          ]),
          WDiv(className: 'h-1'),
          Semantics(
            link: true,
            child: Tooltip(
              message: '${item['source']}, opens the article',
              child: Tappable(
                on_tap: () => open_article(context, item['url'] as String?),
                child: Text(item['title'] as String,
                    style: featured
                        ? display_style(size_title, weight: title_weight, color: tone).copyWith(height: 1.3)
                        : text.titleLarge!.copyWith(fontWeight: FontWeight.w400, height: 1.45, color: tone)),
              ),
            ),
          ),
        ]),
      ),
    ]);

    return WDiv(className: 'py-[18px]', child: post);
  }
}

/// Pemilih saham dengan pencarian. Daftarnya kaca, sama dengan saran pencarian.
class TickerField extends StatefulWidget {
  const TickerField(
      {super.key,
      required this.stocks,
      required this.on_selected,
      this.value,
      this.label = 'Stock',
      this.optional = false});

  final List<dynamic> stocks;
  final String? value;
  final String label;
  final bool optional;

  final ValueChanged<String?> on_selected;

  @override
  State<TickerField> createState() => _TickerFieldState();
}

class _TickerFieldState extends State<TickerField> {
  // pilihan kosong = "No stock" (hanya kalau optional)
  static const no_stock = '';

  late final controller = TextEditingController(text: widget.value ?? '');
  final focus = FocusNode();
  String? selected;
  // true while a pointer is pressed on a menu item: the browser takes focus from the field on that press, which would
  // close the menu before the click lands
  var pressing = false;

  @override
  void initState() {
    super.initState();
    selected = widget.value;
    focus.addListener(() {
      if (!focus.hasFocus && pressing) {
        focus.requestFocus();
        return;
      }
      // teks yang bukan pilihan dikembalikan ke pilihan terakhir saat fokus hilang
      if (!focus.hasFocus && controller.text != (selected ?? '')) controller.text = selected ?? '';
    });
  }

  @override
  void didUpdateWidget(TickerField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && widget.value != selected) {
      selected = widget.value;
      controller.text = widget.value ?? '';
    }
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  Iterable<String> options(TextEditingValue value) {
    final needle = value.text.trim().toLowerCase();
    // kolom berisi pilihan saat ini atau kosong: tampilkan semuanya, seperti menu dropdown
    final all = needle.isEmpty || value.text == selected;
    return [
      if (widget.optional) no_stock,
      for (final stock in widget.stocks)
        if (all || '${stock['ticker']} ${stock['name']}'.toLowerCase().contains(needle)) stock['ticker'] as String,
    ];
  }

  void pick(String ticker) {
    selected = ticker == no_stock ? null : ticker;
    controller.text = selected ?? '';
    focus.unfocus();
    widget.on_selected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => RawAutocomplete<String>(
        textEditingController: controller,
        focusNode: focus,
        displayStringForOption: (ticker) => ticker,
        optionsBuilder: options,
        onSelected: pick,
        fieldViewBuilder: (context, controller, focus, submit) => Semantics(
          label: widget.label,
          child: TextField(
            controller: controller,
            focusNode: focus,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              hintText: widget.label,
              suffixIcon: const SolarIcon('alt-arrow-down', color: muted),
            ),
          ),
        ),
        optionsViewBuilder: (context, on_selected, tickers) {
          final highlighted = AutocompleteHighlightedOption.of(context);
          final list = tickers.toList();
          return Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: GlassSurface(
                glass: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth, maxHeight: 320),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final ticker = list[index];
                      return Listener(
                        onPointerDown: (_) => pressing = true,
                        onPointerUp: (_) => pressing = false,
                        onPointerCancel: (_) => pressing = false,
                        child: InkWell(
                        onTap: () => on_selected(ticker),
                        hoverColor: surface_violet,
                        child: WDiv(
                          className: index == highlighted ? 'bg-raised px-3.5 py-2' : 'px-3.5 py-2',
                          child: WDiv(className: 'flex flex-row items-center gap-2.5 axis-max', children: [
                            if (ticker != no_stock) StockLogo(ticker, size: 28),
                            // dua baris seperti saran pencarian: ticker selalu terbaca di kolom sempit
                            Expanded(
                              child: ticker == no_stock
                                  ? Text('No stock', style: text.labelLarge)
                                  : WDiv(className: 'flex flex-col items-start', children: [
                                      Text(ticker, style: text.labelLarge),
                                      Text(Api.directory[ticker]?['name'] as String? ?? '',
                                          style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ]),
                            ),
                          ]),
                        ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
