import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/format.dart';
import '../theme.dart';
import 'common.dart' show TextTab;
import 'logo.dart';

const donut_size = 170.0;
const _donut_min = 150.0;
const _legend_gap = 14.0;
const _legend_min = 110.0;
const _legend_wanted = 120.0;
const min_logo_px = 14.0;
const _view_box = 260.0;
const _outer_radius = 122.0;
const _inner_radius = 86.0;
const _slice_gap = 0.03;
const _light_tone = Color(0xFFECECF1);
const _dark_tone = Color(0xFF2A2A30);
const _cash_tone = Color(0xFF26262C);
const _other_tone = Color(0xFF3A3A42);
const _dollar_tone = Color(0xFF8A8A94);

class DonutSlice {
  DonutSlice({
    required this.name,
    required this.value,
    required this.tone,
    required this.path,
    required this.centre,
    required this.fit_radius,
    required this.logo_size,
  });

  final String name;
  final double value;
  final Color tone;
  final Path path;
  final Offset centre;
  final double fit_radius;
  final double logo_size;

  bool get has_logo => logo_size >= min_logo_px;
}

Offset _polar(Offset centre, double angle, double radius) =>
    Offset(centre.dx + sin(angle) * radius, centre.dy - cos(angle) * radius);

// Largest circle that fits inside the arc, searched along the ring's mid radius.
(double, double) _best_circle(double start, double end) {
  final half = min((end - start) / 2, pi / 2);
  var best_radius = 0.0;
  var best_distance = _inner_radius;
  var distance = _inner_radius;
  while (distance <= _outer_radius) {
    final radius = min(min(_outer_radius - distance, distance - _inner_radius), distance * sin(half));
    if (radius > best_radius) {
      best_radius = radius;
      best_distance = distance;
    }
    distance += 0.5;
  }
  return (best_radius, best_distance);
}

Color _tone_for(String name) {
  if (name == 'Cash') return _cash_tone;
  if (name == 'Other') return _other_tone;
  return white_logos.contains(name) ? _dark_tone : _light_tone;
}

List<DonutSlice> donut_slices(List<(String, double)> slices, double size) {
  final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
  final result = <DonutSlice>[];
  if (total <= 0) return result;
  final scale = size / _view_box;
  final middle = Offset(size / 2, size / 2);
  final outer = Rect.fromCircle(center: middle, radius: _outer_radius * scale);
  final inner = Rect.fromCircle(center: middle, radius: _inner_radius * scale);
  var angle = 0.0;
  for (final (name, value) in slices) {
    if (value <= 0) continue;
    final span = value / total * 2 * pi;
    final start = angle;
    angle += span;
    final gap = slices.length > 1 ? min(_slice_gap, span / 2) : 0.0;
    final end = start + span - gap;
    final sweep = end - start;
    final inner_end = _polar(middle, end, _inner_radius * scale);
    final path = Path()
      ..arcTo(outer, start - pi / 2, sweep, true)
      ..lineTo(inner_end.dx, inner_end.dy)
      ..arcTo(inner, end - pi / 2, -sweep, false)
      ..close();
    final (fit_radius, fit_distance) = _best_circle(start, end);
    final logo_size = name == 'Other' || name == 'Cash' ? 0.0 : (fit_radius - 1.5) * 1.414 * scale;
    result.add(DonutSlice(
      name: name,
      value: value,
      tone: _tone_for(name),
      path: path,
      centre: _polar(middle, (start + end) / 2, fit_distance * scale),
      fit_radius: fit_radius * scale,
      logo_size: logo_size,
    ));
  }
  return result;
}

String allocation_description(List<(String, double)> slices) {
  final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
  if (total <= 0) return 'Allocation: no holdings';
  final parts = <String>[];
  for (final (name, value) in slices) {
    parts.add('$name ${percent(value / total, 1)}');
  }
  return 'Allocation: ${parts.join(', ')}';
}

enum AllocationView { donut, bars, treemap }

const _view_key = 'allocation_view';
const _tab_height = 44.0;
const _heading_height = 28.0;
const _header_gap = 4.0;
const _inline_tabs_min_width = 272.0;
const _tab_size = 14.0;
const _donut_floor = 100.0;
const _legend_row_min = 16.0;
const _legend_row_max = 22.0;
const _bars_row_max = 52.0;
const _bars_row_min = 18.0;
const _bars_two_line_min = 32.0;

final allocation_view = ValueNotifier<AllocationView>(AllocationView.donut);
var _view_loaded = false;

Future<void> load_allocation_view() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_view_key);
    for (final view in AllocationView.values) {
      if (view.name == saved) allocation_view.value = view;
    }
  } catch (_) {}
  _view_loaded = true;
}

Future<void> choose_allocation_view(AllocationView view) async {
  allocation_view.value = view;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_view_key, view.name);
  } catch (_) {}
}

void reset_allocation_view_for_test() {
  _view_loaded = false;
  allocation_view.value = AllocationView.donut;
}

/// Squarified treemap (Bruls et al.): `values` sorted largest first, result in the same order, tiles fill `bounds`.
List<Rect> squarify(List<double> values, Rect bounds) {
  var total = 0.0;
  for (final value in values) {
    total += value;
  }
  if (values.isEmpty || total <= 0 || bounds.isEmpty) return [];
  final scale = bounds.width * bounds.height / total;
  final areas = [for (final value in values) value * scale];
  final rects = <Rect>[];
  var free = bounds;
  var start = 0;
  while (start < areas.length) {
    final side = min(free.width, free.height);
    var end = start + 1;
    var row_area = areas[start];
    var best = _worst_ratio(areas, start, end, row_area, side);
    while (end < areas.length) {
      final next_area = row_area + areas[end];
      final next = _worst_ratio(areas, start, end + 1, next_area, side);
      if (next > best) break;
      best = next;
      row_area = next_area;
      end++;
    }
    final last_row = end == areas.length;
    if (free.width >= free.height) {
      final row_width = last_row ? free.width : row_area / free.height;
      var top = free.top;
      for (var i = start; i < end; i++) {
        final height = i == end - 1 ? free.bottom - top : areas[i] / row_width;
        rects.add(Rect.fromLTWH(free.left, top, row_width, height));
        top += height;
      }
      free = Rect.fromLTRB(free.left + row_width, free.top, free.right, free.bottom);
    } else {
      final row_height = last_row ? free.height : row_area / free.width;
      var left = free.left;
      for (var i = start; i < end; i++) {
        final width = i == end - 1 ? free.right - left : areas[i] / row_height;
        rects.add(Rect.fromLTWH(left, free.top, width, row_height));
        left += width;
      }
      free = Rect.fromLTRB(free.left, free.top + row_height, free.right, free.bottom);
    }
    start = end;
  }
  return rects;
}

double _worst_ratio(List<double> areas, int start, int end, double row_area, double side) {
  final largest = areas[start];
  final smallest = areas[end - 1];
  final squared = side * side;
  return max(squared * largest / (row_area * row_area), row_area * row_area / (squared * smallest));
}

List<(String, double)> _sorted_slices(List<(String, double)> slices) {
  final result = [
    for (final slice in slices)
      if (slice.$2 > 0) slice
  ];
  result.sort((a, b) => b.$2.compareTo(a.$2));
  return result;
}

/// Donut size for a slot width; the legend takes the rest beside it.
double allocation_donut_size(double width, double max_donut) {
  if (width >= _donut_min + _legend_gap + _legend_min) {
    return (width - _legend_gap - _legend_wanted).clamp(_donut_min, max(_donut_min, max_donut)).toDouble();
  }
  return max(_donut_floor, width - _legend_gap - _legend_min);
}

/// Tabs sit right of the heading when there is room, under it otherwise.
double allocation_header_height(double width) => width >= _inline_tabs_min_width ? _tab_height : _heading_height + _tab_height;

/// Alokasi portofolio dalam tiga tampilan (donut, bar, treemap); pilihan pengguna diingat di shared_preferences.
/// Tinggi panel sama untuk ketiga tampilan: header + celah + kotak grafik setinggi donut.
class Allocation extends StatefulWidget {
  const Allocation(this.slices, {super.key, this.max_donut = donut_size});

  final List<(String, double)> slices;

  /// The donut grows with the slot up to this size; the legend keeps about 120 px.
  final double max_donut;

  @override
  State<Allocation> createState() => _AllocationState();
}

class _AllocationState extends State<Allocation> {
  @override
  void initState() {
    super.initState();
    if (!_view_loaded) load_allocation_view();
  }

  @override
  Widget build(BuildContext context) {
    final slices = widget.slices;
    final total = slices.fold(0.0, (sum, slice) => sum + slice.$2);
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200);
    return ValueListenableBuilder<AllocationView>(
      valueListenable: allocation_view,
      builder: (context, view, _) {
        return LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          final box_height = allocation_donut_size(width, widget.max_donut);
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(view, width),
            const SizedBox(height: _header_gap),
            SizedBox(
              height: box_height,
              child: AnimatedSwitcher(
                duration: duration,
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(view),
                  child: Semantics(
                    label: allocation_description(slices),
                    excludeSemantics: true,
                    child: _chart(view, slices, total, box_height),
                  ),
                ),
              ),
            ),
          ]);
        });
      },
    );
  }

  Widget _header(AllocationView view, double width) {
    final heading = SizedBox(
      height: _heading_height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(header: true, child: WText('Allocation', className: 'font-sans text-heading font-medium text-ink')),
      ),
    );
    if (width >= _inline_tabs_min_width) {
      return SizedBox(
        height: _tab_height,
        child: Row(children: [
          heading,
          Expanded(
            child: Transform.translate(
              offset: const Offset(10, 0),
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: _ViewTabs(view)),
            ),
          ),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading,
      SizedBox(
        height: _tab_height,
        child: Transform.translate(
          offset: const Offset(-10, 0),
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _ViewTabs(view)),
        ),
      ),
    ]);
  }

  Widget _chart(AllocationView view, List<(String, double)> slices, double total, double height) {
    switch (view) {
      case AllocationView.bars:
        return AllocationBars(slices, height: height);
      case AllocationView.treemap:
        return AllocationTreemap(slices, height: height);
      case AllocationView.donut:
        return _donut_with_legend(slices, total, height);
    }
  }

  Widget _donut_with_legend(List<(String, double)> slices, double total, double size) {
    final count = slices.length;
    var gap = 6.0;
    var row_height = ((size - (count - 1) * gap) / max(count, 1)).clamp(0.0, _legend_row_max).toDouble();
    if (row_height < _legend_row_min) {
      gap = 2.0;
      row_height = ((size - (count - 1) * gap) / max(count, 1)).clamp(_legend_row_min, _legend_row_max).toDouble();
    }
    final rows = <Widget>[];
    for (final (name, value) in slices) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(SizedBox(height: row_height, child: _legend_row(name, total == 0 ? 0 : value / total)));
    }
    Widget legend = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    if (count * row_height + max(count - 1, 0) * gap > size) legend = SingleChildScrollView(child: legend);
    return Row(children: [
      AllocationDonut(slices, total: total, size: size),
      const SizedBox(width: _legend_gap),
      Expanded(child: ExcludeSemantics(child: Align(alignment: Alignment.centerLeft, child: legend))),
    ]);
  }

  Widget _legend_row(String name, double fraction) {
    return Row(children: [
      _slice_icon(name, 16),
      const SizedBox(width: 8),
      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: size_body, height: 1.2, color: ink))),
      const SizedBox(width: 8),
      Text(percent(fraction, 1),
          style: TextStyle(fontSize: size_meta, fontWeight: FontWeight.w500, color: ink, fontFeatures: tabular, letterSpacing: tracking(size_meta))),
    ]);
  }
}

Widget _slice_icon(String name, double size) {
  if (name == 'Cash' || name == 'Other') {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _tone_for(name)),
      child: Text(name == 'Cash' ? '\$' : '…', style: TextStyle(fontSize: size * 0.625, color: muted, height: 1)),
    );
  }
  return StockLogo(name, size: size);
}

class _ViewTabs extends StatelessWidget {
  const _ViewTabs(this.selected);

  final AllocationView selected;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _tab(AllocationView.donut, 'Donut'),
      _tab(AllocationView.bars, 'Bars'),
      _tab(AllocationView.treemap, 'Treemap'),
    ]);
  }

  Widget _tab(AllocationView view, String label) {
    return TextTab(label, size: _tab_size, min_height: _tab_height, selected: view == selected, on_tap: () => choose_allocation_view(view));
  }
}

class AllocationBars extends StatelessWidget {
  const AllocationBars(this.slices, {super.key, required this.height});

  final List<(String, double)> slices;
  final double height;

  @override
  Widget build(BuildContext context) {
    final rows = _sorted_slices(slices);
    if (rows.isEmpty) return SizedBox(height: height);
    var total = 0.0;
    for (final row in rows) {
      total += row.$2;
    }
    final largest = rows.first.$2;
    final steps = max(rows.length - 1, 1);
    final row_height = (height / rows.length).clamp(_bars_row_min, _bars_row_max).toDouble();
    final list = Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (index, (name, value)) in rows.indexed)
        _row(name, value, total, value / largest, Color.lerp(primary_strong, primary, 0.7 * index / steps)!, row_height),
    ]);
    if (row_height * rows.length > height) return SingleChildScrollView(child: list);
    return Center(child: list);
  }

  Widget _row(String name, double value, double total, double bar_fraction, Color tone, double row_height) {
    final style = TextStyle(fontFeatures: tabular, letterSpacing: tracking(size_meta));
    final percent_style = style.copyWith(fontSize: size_meta, fontWeight: FontWeight.w500, color: ink, height: 1.2);
    final usd_style = style.copyWith(fontSize: 11, color: muted, height: 1.2);
    final two_line = row_height >= _bars_two_line_min;
    final value_text = two_line
        ? Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Text(percent(value / total, 1), style: percent_style),
            Text(usd(value), style: usd_style),
          ])
        : Row(mainAxisSize: MainAxisSize.min, children: [
            Text(percent(value / total, 1), style: percent_style),
            const SizedBox(width: 8),
            Text(usd(value), style: usd_style),
          ]);
    return SizedBox(
      height: row_height,
      child: Row(children: [
        _slice_icon(name, min(20.0, row_height - 4)),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: ink)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 8,
            child: Stack(alignment: Alignment.centerLeft, children: [
              Container(height: 4, decoration: BoxDecoration(color: primary_soft, borderRadius: BorderRadius.circular(8))),
              FractionallySizedBox(
                widthFactor: bar_fraction.clamp(0.02, 1.0),
                child: Container(height: 8, decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(8))),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: two_line ? 76 : 124,
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: value_text),
        ),
      ]),
    );
  }
}

class AllocationTreemap extends StatelessWidget {
  const AllocationTreemap(this.slices, {super.key, required this.height});

  final List<(String, double)> slices;
  final double height;

  @override
  Widget build(BuildContext context) {
    final rows = _sorted_slices(slices);
    if (rows.isEmpty) return SizedBox(height: height);
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      var total = 0.0;
      for (final row in rows) {
        total += row.$2;
      }
      final rects = squarify([for (final row in rows) row.$2], Rect.fromLTWH(0, 0, width, height));
      return SizedBox(
        width: width,
        height: height,
        child: Stack(children: [
          for (final (index, rect) in rects.indexed)
            Positioned.fromRect(rect: rect.deflate(1), child: _tile(rows[index].$1, rows[index].$2 / total, rect.deflate(1).size)),
        ]),
      );
    });
  }

  Widget _tile(String name, double fraction, Size size) {
    final tone = _tone_for(name);
    final text_color = tone == _light_tone ? background : ink;
    final is_stock = name != 'Cash' && name != 'Other';
    final logo_size = is_stock ? min(min(size.width, size.height) - 12, 32.0) : 0.0;
    final has_logo = logo_size >= min_logo_px;
    final label_height = has_logo ? logo_size + 34 : 30.0;
    final has_label = size.width >= 48 && size.height >= label_height;
    final style = TextStyle(fontFeatures: tabular, fontSize: 11, height: 1.3, color: text_color);
    return Container(
      decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(6)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (has_logo) Image.asset('assets/logos/$name.png', width: logo_size, height: logo_size, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        if (has_logo && has_label) const SizedBox(height: 4),
        if (has_label) ...[
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(fontWeight: FontWeight.w500)),
          Text(percent(fraction, 1), maxLines: 1, style: style),
        ],
      ]),
    );
  }
}

class AllocationDonut extends StatelessWidget {
  const AllocationDonut(this.slices, {super.key, required this.total, this.size = donut_size});

  final List<(String, double)> slices;
  final double total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final donut_slices_list = donut_slices(slices, size);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _DonutPainter(donut_slices_list, usd(total)))),
        for (final slice in donut_slices_list)
          if (slice.has_logo)
            Positioned.fill(
              child: ClipPath(
                clipper: _SliceClipper(slice.path),
                child: Stack(children: [
                  Positioned(
                    left: slice.centre.dx - slice.logo_size / 2,
                    top: slice.centre.dy - slice.logo_size / 2,
                    width: slice.logo_size,
                    height: slice.logo_size,
                    child: Image.asset(
                      'assets/logos/${slice.name}.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ]),
              ),
            ),
      ]),
    );
  }
}

class _SliceClipper extends CustomClipper<Path> {
  _SliceClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_SliceClipper old) => old.path != path;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.total_text);

  final List<DonutSlice> slices;
  final String total_text;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _view_box;
    for (final slice in slices) {
      canvas.drawPath(slice.path, Paint()..color = slice.tone);
      canvas.drawPath(
        slice.path,
        Paint()
          ..color = background
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * scale,
      );
      if (slice.name == 'Cash' && slice.fit_radius * 1.2 >= 10) {
        _paint_text(canvas, '\$', slice.centre, slice.fit_radius * 1.2, _dollar_tone, FontWeight.w400);
      }
    }
    final middle = Offset(size.width / 2, size.height / 2);
    _paint_text(canvas, total_text, middle.translate(0, -2), 17, ink, FontWeight.w500, max_width: _inner_radius * 2 * scale * 0.9);
    _paint_text(canvas, 'Allocation', middle.translate(0, 14), 11, muted, FontWeight.w400);
  }

  void _paint_text(Canvas canvas, String text, Offset centre, double font_size, Color color, FontWeight weight,
      {double? max_width}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: font_family,
          fontSize: font_size,
          fontWeight: weight,
          color: color,
          fontFeatures: tabular,
          letterSpacing: tracking(font_size),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    if (max_width != null && painter.width > max_width) {
      final shrink = max_width / painter.width;
      canvas.scale(shrink, shrink);
    }
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices != slices || old.total_text != total_text;
}
