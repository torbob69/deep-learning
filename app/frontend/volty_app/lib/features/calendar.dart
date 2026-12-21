import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart' show ny_day;
import '../data/paper.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/history.dart' show bleed;
import '../widgets/logo.dart';
import '../widgets/skeleton.dart';
import '../widgets/solar_icon.dart';
import '../widgets/stock_extras.dart' show action_label;
import '../widgets/stroke_icon.dart';
import 'home.dart' show column_gap, wide_width;

const calendar_ranges = [('7 days', 7), ('30 days', 30), ('90 days', 90)];
const calendar_filters = [('all', 'All'), ('mine', 'My stocks'), ('earnings', 'Earnings'), ('dividends', 'Dividends and splits')];
const calendar_views = [('calendar', 'Calendar'), ('agenda', 'Agenda')];

/// The server never returns more than this many days; the range tabs only narrow what is shown.
const calendar_fetch_days = 90;
const _view_key = 'calendar_view';
const _week_days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _past_day = Color(0xFF55555E);

/// Sesi rilis laporan keuangan menurut Finnhub: bmo = sebelum bursa buka, amc = sesudah tutup.
String earnings_session(String? hour) => switch (hour) {
      'bmo' => 'Before market open',
      'amc' => 'After market close',
      _ => 'Time not announced',
    };

String _iso(DateTime day) => '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

DateTime _date(String iso) => DateTime.parse(iso);

String _add_days(String iso, int days) {
  final day = _date(iso);
  return _iso(DateTime(day.year, day.month, day.day + days));
}

String day_heading(String day, String today) {
  final suffix = day == today ? ' · Today' : day == _add_days(today, 1) ? ' · Tomorrow' : '';
  return '${date_label(day)}$suffix';
}

bool _is_market(Map<String, dynamic> event) => event['type'] == 'closed' || event['type'] == 'early_close';

TextStyle _style(double size, {FontWeight? weight, Color color = ink}) =>
    display_style(size, weight: weight, color: color).copyWith(fontFeatures: tabular);

/// Jadwal ke depan: laporan keuangan, ex-date dividen dan split, serta libur dan penutupan lebih awal bursa AS.
/// Dua tampilan: Calendar (radar kepadatan, grid bulan, dan agenda hari) dan Agenda (daftar per hari).
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  var view = 'calendar';
  var days = 30;
  var filter = 'all';
  var held = <String>{};
  String? selected;
  (int, int)? shown_month;
  final query = TextEditingController();

  @override
  void initState() {
    super.initState();
    load_held();
    load_view();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> load_view() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_view_key);
      if (mounted && calendar_views.any((entry) => entry.$1 == saved)) setState(() => view = saved!);
    } catch (_) {}
  }

  Future<void> choose_view(String name) async {
    setState(() => view = name);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_view_key, name);
    } catch (_) {}
  }

  /// Saham yang dipegang ikut dihitung sebagai "My stocks"; tanpa akun, hanya watchlist.
  Future<void> load_held() async {
    try {
      final account = await Paper.account();
      final tickers = {for (final position in account['positions'] as List) position['ticker'] as String};
      if (mounted) setState(() => held = tickers);
    } catch (_) {
      // watchlist saja
    }
  }

  bool mine(String ticker) => held.contains(ticker) || Api.watchlist.value.contains(ticker);

  bool shown(Map<String, dynamic> event) {
    final type = event['type'] as String;
    final ticker = event['ticker'] as String?;
    final needle = query.text.trim().toLowerCase();
    if (needle.isNotEmpty) {
      if (ticker == null) return false;
      final name = (event['name'] as String? ?? '').toLowerCase();
      if (!ticker.toLowerCase().contains(needle) && !name.contains(needle)) return false;
    }
    return switch (filter) {
      'mine' => ticker != null && mine(ticker),
      'earnings' => type == 'earnings',
      'dividends' => type == 'dividend' || type == 'split',
      _ => true,
    };
  }

  void pick(String day) => setState(() {
        selected = day;
        final date = _date(day);
        shown_month = (date.year, date.month);
      });

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
      _top(context),
      WText('Earnings, ex-dividend dates, splits and US market holidays. Times are New York.', className: 'text-meta text-muted'),
      _filters(context),
      Loader<Map<String, dynamic>>(
        skeleton: Skeleton.rows(8),
        load: () async => await Api.get('/calendar/events', {'days': '$calendar_fetch_days'}) as Map<String, dynamic>,
        builder: (context, data) => ValueListenableBuilder<List<String>>(
          valueListenable: Api.watchlist,
          builder: (context, _, _) => _body(context, data),
        ),
      ),
    ]);
  }

  Widget _top(BuildContext context) {
    final controls = [
      for (final (key, label) in calendar_views)
        TextTab(label, size: 14, min_height: 44, selected: view == key, on_tap: () => choose_view(key)),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 520) {
        return WDiv(className: 'flex flex-col items-start gap-1', children: [
          const PageTitle('Calendar'),
          TabsEdge(child: Row(mainAxisSize: MainAxisSize.min, children: controls)),
        ]);
      }
      return Row(children: [
        const Expanded(child: PageTitle('Calendar')),
        // the 44 px tap targets stick out, so the row stays as tall as the title
        Align(
          widthFactor: 1,
          heightFactor: 34 / 44,
          child: Transform.translate(offset: const Offset(10, 0), child: Row(mainAxisSize: MainAxisSize.min, children: controls)),
        ),
      ]);
    });
  }

  Widget _filters(BuildContext context) {
    final tabs = TabsEdge(
      child: Wrap(children: [
        for (final (key, label) in calendar_filters)
          TextTab(label, size: 14, min_height: 44, selected: filter == key, on_tap: () => setState(() => filter = key)),
      ]),
    );
    final field = SizedBox(
      width: 220,
      child: TextField(
        controller: query,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText: 'Filter stocks',
          prefixIcon: Padding(padding: EdgeInsets.all(13), child: StrokeIcon('search', size: 18, color: muted)),
        ),
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 700) {
        return WDiv(className: 'flex flex-col items-start gap-1', children: [tabs, SizedBox(width: constraints.maxWidth, child: field)]);
      }
      return Row(children: [Expanded(child: tabs), field]);
    });
  }

  Widget _range_tabs() => TabsEdge(
        child: Wrap(children: [
          for (final (label, count) in calendar_ranges)
            TextTab('Next $label', size: 14, min_height: 44, selected: days == count, on_tap: () => setState(() => days = count)),
        ]),
      );

  Widget _body(BuildContext context, Map<String, dynamic> data) {
    final today = data['from'] as String? ?? ny_day(DateTime.now().toUtc());
    final fetched_end = data['to'] as String? ?? _add_days(today, calendar_fetch_days);
    final events = [
      for (final event in data['events'] as List)
        if (shown(event as Map<String, dynamic>)) event,
    ];
    final range_end = _add_days(today, days);
    final ranged = [for (final event in events) if ((event['day'] as String).compareTo(range_end) <= 0) event];
    if (view == 'agenda') {
      return WDiv(className: 'flex flex-col items-stretch', children: [
        _range_tabs(),
        _agenda(context, ranged, today),
      ]);
    }
    return _calendar(context, events, ranged, today, fetched_end);
  }

  // ---- Agenda ----

  Widget _empty() => WDiv(
        className: 'py-6',
        child: WText(filter == 'mine' ? 'Nothing coming up for your watchlist or holdings in this period.' : 'Nothing scheduled in this period.',
            className: 'text-body text-muted'),
      );

  Widget _agenda(BuildContext context, List<Map<String, dynamic>> events, String today) {
    if (events.isEmpty) return _empty();
    final groups = <(String, List<Map<String, dynamic>>)>[];
    for (final event in events) {
      final day = event['day'] as String;
      if (groups.isEmpty || groups.last.$1 != day) groups.add((day, []));
      groups.last.$2.add(event);
    }
    return LayoutBuilder(builder: (context, constraints) {
      final gutter = constraints.maxWidth < 520 ? 64.0 : 92.0;
      return WDiv(className: 'flex flex-col items-stretch', children: [
        for (final (day, items) in groups)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: gutter, child: _gutter(day, today)),
              Expanded(child: Column(children: [for (final event in items) _row(context, event)])),
            ]),
          ),
      ]);
    });
  }

  Widget _gutter(String day, String today) {
    final date = _date(day);
    final soon = day == today;
    final color = soon ? primary_strong : ink;
    final month = '${_months[date.month - 1]}${date.year == _date(today).year ? '' : ' ${date.year}'}';
    return Semantics(
      header: true,
      label: day_heading(day, today),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(soon ? 'Today' : _week_days[date.weekday - 1],
                style: display_style(size_meta, weight: FontWeight.w500, color: soon ? primary_strong : muted)),
            Text('${date.day}', style: display_style(size_hero, weight: FontWeight.w400, color: color, height: 1.1)),
            Text(month, style: display_style(size_meta, color: muted)),
          ]),
        ),
      ),
    );
  }

  // ---- Calendar: radar, month grid, selected day ----

  Widget _calendar(BuildContext context, List<Map<String, dynamic>> events, List<Map<String, dynamic>> ranged, String today, String fetched_end) {
    final chosen = selected ?? today;
    final first_month = (_date(today).year, _date(today).month);
    final last_month = (_date(fetched_end).year, _date(fetched_end).month);
    var month = shown_month ?? (_date(chosen).year, _date(chosen).month);
    if (month.$1 * 12 + month.$2 < first_month.$1 * 12 + first_month.$2) month = first_month;
    if (month.$1 * 12 + month.$2 > last_month.$1 * 12 + last_month.$2) month = last_month;

    final by_day = <String, List<Map<String, dynamic>>>{};
    for (final event in events) {
      by_day.putIfAbsent(event['day'] as String, () => []).add(event);
    }
    final counts = <String, int>{};
    final market_days = <String>{};
    for (final event in ranged) {
      final day = event['day'] as String;
      if (_is_market(event)) {
        market_days.add(day);
      } else {
        counts[day] = (counts[day] ?? 0) + 1;
      }
    }

    final grid = _MonthGrid(
      year: month.$1,
      month: month.$2,
      today: today,
      selected: chosen,
      by_day: by_day,
      mine: mine,
      has_previous: month.$1 * 12 + month.$2 > first_month.$1 * 12 + first_month.$2,
      has_next: month.$1 * 12 + month.$2 < last_month.$1 * 12 + last_month.$2,
      on_pick: (day) => setState(() => selected = day),
      on_month: (delta) => setState(() {
        final moved = DateTime(month.$1, month.$2 + delta);
        shown_month = (moved.year, moved.month);
      }),
      on_today: () => pick(today),
    );
    final day_events = [for (final event in by_day[chosen] ?? const <Map<String, dynamic>>[]) event];
    final coming = [
      for (final entry in events)
        if ((entry['day'] as String).compareTo(chosen) > 0 && !_is_market(entry)) entry
    ].take(4).toList();
    final panel = WDiv(className: 'flex flex-col items-stretch', children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Semantics(header: true, child: Text(day_heading(chosen, today), style: display_style(size_heading, weight: FontWeight.w500))),
      ),
      if (day_events.isEmpty)
        WDiv(className: 'py-3', child: WText('Nothing scheduled this day.', className: 'text-body text-muted'))
      else
        for (final event in day_events) _row(context, event),
      if (coming.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 2),
          child: Text('Coming up', style: display_style(14, weight: FontWeight.w500, color: muted)),
        ),
        for (final event in coming) _coming_row(context, event),
      ],
    ]);

    return WDiv(className: 'flex flex-col items-stretch gap-5', children: [
      _Radar(
        today: today,
        days: days,
        counts: counts,
        market_days: market_days,
        selected: chosen,
        on_pick: pick,
        trailing: _range_tabs(),
      ),
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < wide_width) {
          return WDiv(className: 'flex flex-col items-stretch gap-6', children: [grid, panel]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: grid),
          const SizedBox(width: column_gap),
          Expanded(flex: 2, child: panel),
        ]);
      }),
    ]);
  }

  Widget _coming_row(BuildContext context, Map<String, dynamic> event) {
    final ticker = event['ticker'] as String;
    final title = switch (event['type']) { 'earnings' => 'Earnings', 'dividend' => 'Ex-dividend', _ => 'Stock split' };
    return bleed(
      Tappable(
        on_tap: () => pick(event['day'] as String),
        hover: primary_soft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(spacing: 10, children: [
            StockLogo(ticker, size: 28),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ticker, style: display_style(size_body, weight: FontWeight.w500)),
                Text(title, style: display_style(size_meta, color: muted)),
              ]),
            ),
            Text(short_date(event['day'] as String), style: _style(size_body)),
          ]),
        ),
      ),
      10,
    );
  }

  // ---- Rows ----

  Widget _row(BuildContext context, Map<String, dynamic> event) {
    final type = event['type'] as String;
    if (_is_market(event)) {
      final text = type == 'closed'
          ? 'US stock market closed: ${event['label']}'
          : 'US stock market closes early at ${event['label']}';
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(spacing: 10, children: [
          StrokeIcon(type == 'closed' ? 'closed' : 'clock', color: muted),
          Expanded(child: Text(text, style: display_style(size_body, color: muted))),
        ]),
      );
    }
    final ticker = event['ticker'] as String;
    final (icon, title, detail) = switch (type) {
      'earnings' => (
          'earnings',
          'Earnings',
          [
            earnings_session(event['hour'] as String?),
            if (event['quarter'] != null) 'Q${event['quarter']} ${event['year']}',
            if (event['eps_estimate'] != null) 'EPS est. ${usd(event['eps_estimate'] as num)}',
          ].join(' · ')
        ),
      'dividend' => (
          'coins',
          'Ex-dividend',
          [
            action_label({...event, 'kind': 'dividend'}),
            if (event['pay_date'] != null) 'paid ${short_date(event['pay_date'] as String)}',
          ].join(', ')
        ),
      _ => ('split', 'Stock split', action_label({...event, 'kind': 'split'})),
    };
    final who = Row(spacing: 10, children: [
      StockLogo(ticker, size: 32),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Text(ticker, style: display_style(size_body, weight: FontWeight.w500)),
            if (mine(ticker)) const SolarIcon('star-solid', size: 14, color: primary_strong),
          ]),
          Text(event['name'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: display_style(size_meta, color: muted)),
        ]),
      ),
    ]);
    Widget what(CrossAxisAlignment side) => Column(crossAxisAlignment: side, children: [
          Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            StrokeIcon(icon, color: muted),
            Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display_style(size_body))),
          ]),
          Text(detail, textAlign: side == CrossAxisAlignment.end ? TextAlign.right : TextAlign.left, style: display_style(size_meta, color: muted)),
        ]);
    return bleed(
      Tappable(
        on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
        hover: primary_soft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          // narrow rows stack the event under the stock, so neither side gets squeezed
          child: LayoutBuilder(builder: (context, box) {
            if (box.maxWidth < 440) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                who,
                Padding(padding: const EdgeInsets.only(left: 42), child: what(CrossAxisAlignment.start)),
              ]);
            }
            return Row(spacing: 12, children: [Expanded(child: who), Expanded(child: what(CrossAxisAlignment.end))]);
          }),
        ),
      ),
      10,
    );
  }
}

/// Deretan batang tipis: berapa acara saham jatuh di tiap hari. Titik menandai libur atau penutupan lebih awal.
class _Radar extends StatefulWidget {
  const _Radar({
    required this.today,
    required this.days,
    required this.counts,
    required this.market_days,
    required this.selected,
    required this.on_pick,
    required this.trailing,
  });

  final String today;
  final int days;
  final Map<String, int> counts;
  final Set<String> market_days;
  final String selected;
  final ValueChanged<String> on_pick;
  final Widget trailing;

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> {
  String? hovered;

  String day_at(double dx, double width) {
    final slots = widget.days + 1;
    final index = (dx / (width / slots)).floor().clamp(0, slots - 1);
    return _add_days(widget.today, index);
  }

  String readout() {
    final day = hovered;
    if (day == null) return 'Tap a bar or a date. Dots mark market holidays and early closes.';
    final count = widget.counts[day] ?? 0;
    return '${day_heading(day, widget.today)}, ${count == 0 ? 'no stock events' : '$count ${count == 1 ? 'event' : 'events'}'}';
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-1', children: [
      LayoutBuilder(builder: (context, constraints) {
        final text = Text(readout(), style: display_style(size_meta, color: muted), maxLines: 2, overflow: TextOverflow.ellipsis);
        if (constraints.maxWidth < 560) {
          return WDiv(className: 'flex flex-col items-start', children: [widget.trailing, text]);
        }
        return Row(children: [Expanded(child: text), widget.trailing]);
      }),
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          label: 'Stock events per day for the next ${widget.days} days. Use the month grid to read a day.',
          container: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onHover: (event) => setState(() => hovered = day_at(event.localPosition.dx, width)),
            onExit: (_) => setState(() => hovered = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => widget.on_pick(day_at(details.localPosition.dx, width)),
              child: CustomPaint(size: Size(width, 84), painter: _RadarPainter(widget)),
            ),
          ),
        );
      }),
    ]);
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.radar)
      : counts = Map.of(radar.counts),
        market_days = Set.of(radar.market_days),
        selected = radar.selected;

  final _Radar radar;
  final Map<String, int> counts;
  final Set<String> market_days;
  final String selected;

  @override
  void paint(Canvas canvas, Size size) {
    final slots = radar.days + 1;
    final step = size.width / slots;
    final bar_width = max(2.0, min(18.0, step - 3));
    for (var index = 0; index < slots; index++) {
      final day = _add_days(radar.today, index);
      final count = counts[day] ?? 0;
      final x = index * step + (step - bar_width) / 2;
      final height = count == 0 ? 3.0 : min(12.0 + count * 14, 66.0);
      final weekend = _date(day).weekday >= 6;
      final color = day == selected ? primary_strong : (count > 0 ? hint : border);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - 16 - height, bar_width, height), const Radius.circular(2)),
        Paint()..color = color.withValues(alpha: weekend && count == 0 ? 0.5 : 1),
      );
      if (market_days.contains(day)) canvas.drawCircle(Offset(x + bar_width / 2, size.height - 6), 2.5, Paint()..color = muted);
      if (day == radar.today) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - 3, bar_width, 2), const Radius.circular(1)),
          Paint()..color = primary_strong,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.selected != selected || old.radar.days != radar.days || old.radar.today != radar.today || !_same(old.counts, counts) || old.market_days.length != market_days.length;

  bool _same(Map<String, int> a, Map<String, int> b) => a.length == b.length && a.entries.every((entry) => b[entry.key] == entry.value);
}

/// Grid satu bulan, Senin di kiri. Hari dengan acara menampilkan logo sahamnya (maksimal tiga) atau satu titik untuk hari bursa khusus.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.month,
    required this.today,
    required this.selected,
    required this.by_day,
    required this.mine,
    required this.has_previous,
    required this.has_next,
    required this.on_pick,
    required this.on_month,
    required this.on_today,
  });

  final int year;
  final int month;
  final String today;
  final String selected;
  final Map<String, List<Map<String, dynamic>>> by_day;
  final bool Function(String ticker) mine;
  final bool has_previous;
  final bool has_next;
  final ValueChanged<String> on_pick;
  final ValueChanged<int> on_month;
  final VoidCallback on_today;

  @override
  Widget build(BuildContext context) {
    final lead = (DateTime(year, month, 1).weekday - 1) % 7;
    final count = DateTime(year, month + 1, 0).day;
    final cells = <Widget>[
      for (var blank = 0; blank < lead; blank++) const SizedBox.shrink(),
      for (var day = 1; day <= count; day++) _cell(DateTime(year, month, day)),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    return WDiv(className: 'flex flex-col items-stretch', children: [
      Row(children: [
        Expanded(
          child: Semantics(header: true, child: Text('${_months[month - 1]} $year', style: display_style(size_heading, weight: FontWeight.w500))),
        ),
        TextButton(onPressed: on_today, child: const Text('Today')),
        _NavButton('alt-arrow-left', 'Previous month', has_previous ? () => on_month(-1) : null),
        _NavButton('alt-arrow-right', 'Next month', has_next ? () => on_month(1) : null),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (final name in _week_days)
          Expanded(
            child: SizedBox(
              height: 28,
              child: Center(child: Text(name, style: display_style(size_meta, weight: FontWeight.w500, color: muted))),
            ),
          ),
      ]),
      for (var week = 0; week < cells.length ~/ 7; week++)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var column = 0; column < 7; column++) Expanded(child: cells[week * 7 + column]),
          ]),
        ),
    ]);
  }

  Widget _cell(DateTime date) {
    final day = _iso(date);
    final events = by_day[day] ?? const <Map<String, dynamic>>[];
    final stocks = [for (final event in events) if (!_is_market(event)) event['ticker'] as String];
    final market = events.any(_is_market);
    final chosen = day == selected;
    final color = chosen || day == today ? primary_strong : (day.compareTo(today) < 0 ? _past_day : ink);
    final label = '${day_heading(day, today)}, ${events.length} ${events.length == 1 ? 'event' : 'events'}';
    return Semantics(
      label: label,
      button: true,
      selected: chosen,
      excludeSemantics: true,
      onTap: () => on_pick(day),
      child: Tappable(
        on_tap: () => on_pick(day),
        color: chosen ? primary_soft : Colors.transparent,
        hover: chosen ? primary_soft : surface_violet,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 74),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
              Text('${date.day}', style: _style(size_body, weight: chosen ? FontWeight.w500 : FontWeight.w400, color: color)),
              if (stocks.isNotEmpty)
                _logos(stocks, chosen)
              else if (market)
                Container(width: 5, height: 5, decoration: const BoxDecoration(color: muted, shape: BoxShape.circle)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _logos(List<String> tickers, bool chosen) {
    final shown = tickers.take(3).toList();
    const step = 14.0;
    final ring = chosen ? primary_soft : shell;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 21,
        width: 21 + (shown.length - 1) * step,
        child: Stack(children: [
          for (final (index, ticker) in shown.indexed)
            Positioned(
              left: index * step,
              child: Container(
                width: 21,
                height: 21,
                decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
                child: Center(child: StockLogo(ticker, size: 18)),
              ),
            ),
        ]),
      ),
      if (tickers.length > shown.length)
        Padding(padding: const EdgeInsets.only(left: 3), child: Text('+${tickers.length - shown.length}', style: display_style(size_meta, color: muted))),
    ]),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton(this.icon, this.label, this.on_tap);

  final String icon;
  final String label;
  final VoidCallback? on_tap;

  @override
  Widget build(BuildContext context) {
    final enabled = on_tap != null;
    final glyph = SizedBox(width: 44, height: 44, child: Center(child: SolarIcon(icon, size: 20, color: enabled ? ink : muted.withValues(alpha: 0.5))));
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      onTap: on_tap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: enabled ? Tappable(on_tap: on_tap!, hover: primary_soft, corner: 22, child: glyph) : glyph,
      ),
    );
  }
}
