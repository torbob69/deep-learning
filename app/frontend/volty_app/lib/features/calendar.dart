import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart' show ny_day;
import '../data/paper.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/skeleton.dart';
import '../widgets/solar_icon.dart';
import '../widgets/stock_extras.dart' show action_label;

const calendar_ranges = [('7 days', 7), ('30 days', 30), ('90 days', 90)];
const calendar_filters = [('all', 'All'), ('mine', 'My stocks'), ('earnings', 'Earnings'), ('dividends', 'Dividends and splits')];

/// Sesi rilis laporan keuangan menurut Finnhub: bmo = sebelum bursa buka, amc = sesudah tutup.
String earnings_session(String? hour) => switch (hour) {
      'bmo' => 'Before market open',
      'amc' => 'After market close',
      _ => 'Time not announced',
    };

String day_heading(String day) {
  final today = ny_day(DateTime.now().toUtc());
  final tomorrow = ny_day(DateTime.now().toUtc().add(const Duration(days: 1)));
  final suffix = day == today ? ' · Today' : day == tomorrow ? ' · Tomorrow' : '';
  return '${date_label(day)}$suffix';
}

/// Jadwal ke depan: laporan keuangan, ex-date dividen dan split, serta libur dan penutupan lebih awal bursa AS.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  var days = 30;
  var filter = 'all';
  var refresh = 0;
  var held = <String>{};

  @override
  void initState() {
    super.initState();
    load_held();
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
    return switch (filter) {
      'mine' => ticker != null && mine(ticker),
      'earnings' => type == 'earnings',
      'dividends' => type == 'dividend' || type == 'split',
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-4', children: [
      const PageTitle('Calendar'),
      WText('Earnings, ex-dividend dates, splits and US market holidays. Times are New York.', className: 'text-meta text-muted'),
      TabsEdge(
        child: Wrap(children: [
          for (final (label, count) in calendar_ranges)
            TextTab('Next $label', selected: days == count, on_tap: () => setState(() {
                  days = count;
                  refresh++;
                })),
        ]),
      ),
      FilterStrip([
        for (final (key, label) in calendar_filters) TextTab(label, selected: filter == key, on_tap: () => setState(() => filter = key)),
      ]),
      Loader<Map<String, dynamic>>(
        refresh: refresh,
        skeleton: Skeleton.rows(8),
        load: () async => await Api.get('/calendar/events', {'days': '$days'}) as Map<String, dynamic>,
        builder: (context, data) => ValueListenableBuilder<List<String>>(
          valueListenable: Api.watchlist,
          builder: (context, _, _) => _list(context, [
            for (final event in data['events'] as List)
              if (shown(event as Map<String, dynamic>)) event,
          ]),
        ),
      ),
    ]);
  }

  Widget _list(BuildContext context, List<Map<String, dynamic>> events) {
    if (events.isEmpty) {
      return WText(filter == 'mine' ? 'Nothing coming up for your watchlist or holdings in this period.' : 'Nothing scheduled in this period.',
          className: 'text-body text-muted');
    }
    final children = <Widget>[];
    String? current;
    for (final event in events) {
      final day = event['day'] as String;
      if (day != current) {
        current = day;
        children.add(WDiv(
          className: 'pt-4 pb-1',
          child: Semantics(header: true, child: WText(day_heading(day), className: 'text-body font-medium text-ink')),
        ));
      }
      children.add(_row(context, event));
    }
    return WDiv(className: 'flex flex-col items-stretch', children: children);
  }

  Widget _row(BuildContext context, Map<String, dynamic> event) {
    final type = event['type'] as String;
    if (type == 'closed' || type == 'early_close') {
      final text = type == 'closed'
          ? 'US stock market closed: ${event['label']}'
          : 'US stock market closes early at ${event['label']}';
      return WDiv(className: 'flex flex-row items-center gap-3 py-2', children: [
        const SolarIcon('calendar', size: 22, color: muted),
        WDiv(className: 'flex-1', child: WText(text, className: 'text-body text-muted')),
      ]);
    }
    final ticker = event['ticker'] as String;
    final (title, detail) = switch (type) {
      'earnings' => (
          'Earnings',
          [
            earnings_session(event['hour'] as String?),
            if (event['quarter'] != null) 'Q${event['quarter']} ${event['year']}',
            if (event['eps_estimate'] != null) 'EPS est. ${usd(event['eps_estimate'] as num)}',
          ].join(' · ')
        ),
      'dividend' => (
          'Ex-dividend',
          [
            action_label({...event, 'kind': 'dividend'}),
            if (event['pay_date'] != null) 'paid ${short_date(event['pay_date'] as String)}',
          ].join(', ')
        ),
      _ => ('Stock split', action_label({...event, 'kind': 'split'})),
    };
    return Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      child: WDiv(className: 'flex flex-row items-center gap-3 py-2', children: [
        StockLogo(ticker, size: 32),
        WDiv(className: 'flex-1 flex flex-col items-start', children: [
          WDiv(className: 'flex flex-row items-center gap-1.5', children: [
            WText(ticker, className: 'text-body font-medium text-ink'),
            if (mine(ticker)) const SolarIcon('star-solid', size: 14, color: primary_strong),
          ]),
          WText(event['name'] as String? ?? '', className: 'text-meta text-muted truncate'),
        ]),
        WDiv(className: 'flex-1 flex flex-col items-end', children: [
          WText(title, className: 'text-body text-ink'),
          WText(detail, className: 'text-meta text-muted text-right'),
        ]),
      ]),
    );
  }
}
