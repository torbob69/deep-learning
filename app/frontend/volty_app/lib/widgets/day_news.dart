import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import 'common.dart';
import 'skeleton.dart';
import 'progressive_blur.dart';

const _meta_class = 'font-sans text-meta font-normal leading-[18.85] text-muted';

TextStyle _meta_style() => TextStyle(letterSpacing: tracking(size_meta));

typedef PickDay = void Function(int index, double x);

/// Membungkus grafik sentimen harian: sorot atau ketuk sebuah hari untuk melihat beritanya.
class DayNewsChart extends StatefulWidget {
  const DayNewsChart(
      {super.key, required this.days, required this.plot_height, required this.chart, this.ticker});

  /// Hari sentimen (YYYY-MM-DD), sejajar dengan indeks grafik.
  final List<String> days;
  final double plot_height;

  /// null = seluruh pasar.
  final String? ticker;
  final Widget Function(int? held, PickDay on_hover, PickDay on_tap, VoidCallback on_exit) chart;

  @override
  State<DayNewsChart> createState() => _DayNewsChartState();
}

class _DayNewsChartState extends State<DayNewsChart> {
  final portal = OverlayPortalController();
  final focus = FocusNode();
  Timer? opening, closing;
  ScrollPosition? scroll;

  String? day;
  Rect anchor = Rect.zero;
  double day_x = 0;

  /// Dibuka dengan klik atau Enter: tidak berganti saat kursor lewat dan tidak tertutup sendiri.
  var pinned = false;
  int? pending;

  /// Hari yang dipilih lewat keyboard.
  int? keyed;
  double width = 0;

  bool get open => portal.isShowing;

  @override
  void dispose() {
    opening?.cancel();
    closing?.cancel();
    HardwareKeyboard.instance.removeHandler(on_escape);
    scroll?.removeListener(close);
    focus.dispose();
    super.dispose();
  }

  void show(int index, double x) {
    if (!mounted || index >= widget.days.length) return;
    final box = context.findRenderObject() as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
    if (!open) {
      HardwareKeyboard.instance.addHandler(on_escape);
      // posisinya dihitung sekali; kalau halaman digulir, popup ditutup
      scroll = Scrollable.maybeOf(context)?.position?..addListener(close);
    }
    setState(() {
      day = widget.days[index];
      anchor = origin & Size(box.size.width, widget.plot_height);
      day_x = x;
    });
    portal.show();
  }

  void close() {
    opening?.cancel();
    closing?.cancel();
    pending = null;
    pinned = false;
    if (!open) return;
    HardwareKeyboard.instance.removeHandler(on_escape);
    scroll?.removeListener(close);
    scroll = null;
    portal.hide();
    if (mounted) setState(() => day = null);
  }

  bool on_escape(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return false;
    // halaman lain sudah menutupi popup ini: Escape milik halaman itu
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    close();
    return true;
  }

  void hover(int index, double x) {
    closing?.cancel();
    if (pinned || index == pending) return;
    opening?.cancel();
    pending = index;
    if (open && widget.days[index] == day) return;
    // jeda: kursor yang hanya lewat menuju popup tidak mengganti harinya
    opening = Timer(Duration(milliseconds: open ? 250 : 150), () => show(index, x));
  }

  void leave() {
    opening?.cancel();
    pending = null;
    if (pinned) return;
    closing?.cancel();
    closing = Timer(const Duration(milliseconds: 300), close);
  }

  void tap(int index, double x) {
    opening?.cancel();
    closing?.cancel();
    pinned = true;
    show(index, x);
  }

  KeyEventResult on_key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || widget.days.isEmpty) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final step = key == LogicalKeyboardKey.arrowLeft ? -1 : (key == LogicalKeyboardKey.arrowRight ? 1 : 0);
    // posisi perkiraan; cukup untuk menaruh popup dekat harinya
    double x_of(int index) => widget.days.length < 2 ? width / 2 : width * index / (widget.days.length - 1);
    if (step != 0) {
      final next = keyed == null ? widget.days.length - 1 : (keyed! + step).clamp(0, widget.days.length - 1);
      setState(() => keyed = next);
      if (open) show(next, x_of(next));
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      final at = keyed ?? widget.days.length - 1;
      setState(() => keyed = at);
      tap(at, x_of(at));
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final index = open && day != null ? widget.days.indexOf(day!) : keyed;
    return TapRegion(
      groupId: this,
      onTapOutside: (_) => close(),
      child: OverlayPortal(
        controller: portal,
        overlayChildBuilder: (_) => _popup(),
        child: Semantics(
          container: true,
          hint: 'Left and right arrows choose a day, Enter lists its news',
          value: keyed == null ? null : date_label(widget.days[min(keyed!, widget.days.length - 1)]),
          child: Focus(
            focusNode: focus,
            onKeyEvent: on_key,
            onFocusChange: (value) {
              if (!value) setState(() => keyed = null);
            },
            child: LayoutBuilder(builder: (context, constraints) {
              width = constraints.maxWidth;
              return widget.chart(index != null && index >= 0 && index < widget.days.length ? index : null, hover, tap, leave);
            }),
          ),
        ),
      ),
    );
  }

  Widget _popup() {
    final shown = day;
    if (shown == null) return const SizedBox.shrink();
    return CustomSingleChildLayout(
      delegate: _PopupPlace(anchor, day_x),
      child: TapRegion(
        groupId: this,
        child: MouseRegion(
          onEnter: (_) {
            opening?.cancel();
            closing?.cancel();
            pending = null;
          },
          onExit: (_) => leave(),
          // di luar SelectionArea halaman, supaya klik tidak ditangkap pemilihan teks
          child: SelectionContainer.disabled(
            child: _DayNews(shown, widget.ticker, on_close: close, key: ValueKey('$shown ${widget.ticker}')),
          ),
        ),
      ),
    );
  }
}

/// Di bawah grafik kalau muat, kalau tidak di atasnya; selalu di dalam layar.
class _PopupPlace extends SingleChildLayoutDelegate {
  _PopupPlace(this.anchor, this.x);

  final Rect anchor;
  final double x;

  static const _edge = 8.0;

  bool below(double screen) {
    final space = screen - anchor.bottom;
    return space >= 280 || space >= anchor.top;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = min(360.0, constraints.maxWidth - 2 * _edge);
    final screen = constraints.maxHeight;
    final space = (below(screen) ? screen - anchor.bottom : anchor.top) - 2 * _edge;
    // layar sangat pendek: boleh menutupi grafik daripada tinggal beberapa piksel
    final height = space >= 160 ? min(380.0, space) : min(380.0, screen - 2 * _edge);
    return BoxConstraints(minWidth: width, maxWidth: width, maxHeight: max(height, 0));
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final left = (anchor.left + x - child.width / 2).clamp(_edge, max(_edge, size.width - child.width - _edge));
    final top = below(size.height) ? anchor.bottom + 4 : anchor.top - 4 - child.height;
    return Offset(left.toDouble(), top.clamp(_edge, max(_edge, size.height - child.height - _edge)).toDouble());
  }

  @override
  bool shouldRelayout(_PopupPlace old) => old.anchor != anchor || old.x != x;
}

class _DayNews extends StatefulWidget {
  const _DayNews(this.day, this.ticker, {super.key, required this.on_close});

  final String day;
  final String? ticker;
  final VoidCallback on_close;

  @override
  State<_DayNews> createState() => _DayNewsState();
}

class _DayNewsState extends State<_DayNews> {
  static const market_limit = 5;

  late Future<List<dynamic>?> news = load();

  Future<List<dynamic>?> load() => Api.day_news(widget.day, widget.ticker);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'News of ${date_label(widget.day)}',
      // kaca yang sama dengan saran pencarian, supaya grafik di belakangnya tetap terasa
      child: GlassBlur(
        corners: BorderRadius.circular(radius),
        child: Material(
            color: surface.withValues(alpha: 0.62),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius), side: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
            clipBehavior: Clip.antiAlias,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              WDiv(
                className: 'flex flex-row items-center pl-[14px] pr-1 pt-1',
                children: [
                  WDiv(
                    className: 'flex-1',
                    child: WText(date_label(widget.day),
                        className: 'font-sans text-body font-medium leading-[20.25] text-ink',
                        textStyle: TextStyle(letterSpacing: tracking(size_body))),
                  ),
                  IconButton(
                      tooltip: 'Close (Esc)',
                      iconSize: 18,
                      color: muted,
                      icon: const Icon(Icons.close),
                      onPressed: widget.on_close),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                  child: FutureBuilder<List<dynamic>?>(
                    future: news,
                    builder: (context, snapshot) {
                      Widget note(String value) =>
                          WDiv(className: 'pl-2 pr-2 pt-1 pb-2', child: WText(value, className: _meta_class, textStyle: _meta_style()));
                      if (snapshot.hasError) {
                        return WDiv(
                          className: 'px-2',
                          child: ErrorBox(snapshot.error!, on_retry: () => setState(() {
                                news = load();
                              })),
                        );
                      }
                      if (snapshot.connectionState != ConnectionState.done) {
                        return WDiv(className: 'p-2', child: Skeleton.lines(4));
                      }
                      final items = snapshot.data;
                      if (items == null) return note('News for this day is not available');
                      if (items.isEmpty) return note('No news on this day.');
                      return _list(context, items, note);
                    },
                  ),
                ),
              ),
            ]),
          ),
      ),
    );
  }

  Widget _list(BuildContext context, List<dynamic> items, Widget Function(String) note) {
    var shown = items;
    // seluruh pasar: hanya skor terkuat, yang terbaru lebih dulu kalau sama kuat
    if (widget.ticker == null) {
      double strength(dynamic item) => ((item['score'] as num?) ?? 0).abs().toDouble();
      final sorted = [...items]..sort((a, b) {
          final by_score = strength(b).compareTo(strength(a));
          return by_score != 0 ? by_score : '${b['published_at']}'.compareTo('${a['published_at']}');
        });
      shown = sorted.take(market_limit).toList();
    }
    final more = items.length - shown.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.ticker == null && more > 0) note('The ${shown.length} strongest of ${articles(items.length)}'),
      for (final item in shown)
        Semantics(
          link: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            hoverColor: Colors.white10,
            onTap: () => open_article(context, item['url'] as String?),
            child: WDiv(
              className: 'flex flex-col items-start gap-0.5 px-2 py-2',
              children: [
                WText(item['title'] as String,
                    className: 'font-sans text-body font-normal leading-[20.25] text-ink',
                    textStyle: TextStyle(letterSpacing: tracking(size_body))),
                WDiv(className: 'wrap gap-x-2.5', children: [
                  WText(score((item['score'] as num?) ?? 0),
                      semanticsLabel:
                          '${sentiment_labels[item['label']] ?? item['label']}, score ${score((item['score'] as num?) ?? 0)}',
                      foregroundColor: sentiment_color(item['label'] as String?),
                      className: 'font-sans text-meta font-medium leading-[16.9]',
                      textStyle: TextStyle(fontFeatures: tabular, letterSpacing: tracking(size_meta))),
                  if (widget.ticker == null)
                    WText((item['tickers'] as List).map((ticker) => '\$$ticker').join(' '),
                        className: _meta_class, textStyle: _meta_style()),
                  WText('${item['source']}', className: _meta_class, textStyle: _meta_style()),
                ]),
              ],
            ),
          ),
        ),
      if (more > 0) note('${articles(more)} more that day'),
    ]);
  }
}
