import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../widgets/common.dart';
import '../widgets/market.dart';
import 'stocks.dart';
import '../widgets/skeleton.dart';

/// Peta 11 sektor; pilih satu untuk melihat saham di dalamnya.
class SectorsPage extends StatefulWidget {
  const SectorsPage({super.key});

  @override
  State<SectorsPage> createState() => _SectorsPageState();
}

class _SectorsPageState extends State<SectorsPage> {
  String? selected;

  Future<(Map<String, dynamic>, List<dynamic>, Map<String, dynamic>)> load() async {
    final stocks = await Api.stocks();
    final sectors = await Api.get('/sectors/today') as Map<String, dynamic>;
    return (sectors, stocks, await load_live());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      const PageTitle('Sectors'),
      Loader<(Map<String, dynamic>, List<dynamic>, Map<String, dynamic>)>(
        skeleton: Column(spacing: 24, children: [Skeleton.block(230), Skeleton.rows(4)]),
        load: load,
        builder: (context, data) {
          final (summary, stocks, live) = data;
          final sectors = summary['sectors'] as List;
          if (sectors.isEmpty) return const Text('The sector summary is not available yet.');
          final busiest = [...sectors]..sort((a, b) => (b['n'] as num).compareTo(a['n'] as num));
          final name = selected ?? busiest.first['sector'] as String;
          final item = sectors.firstWhere((row) => row['sector'] == name, orElse: () => busiest.first);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            Text('Green is positive, red negative, violet selected. As of 09:00 New York, ${date_label(summary['day'] as String?)}',
                style: text.bodySmall),
            SectorHeatmap(sectors, selected: name, row_height: 76, on_select: (value) => setState(() => selected = value)),
            Wrap(spacing: 16, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Semantics(header: true, child: Text(name, style: text.titleLarge)),
              Text(item['s'] == null ? 'no news' : 'Sentiment ${score(item['s'] as num)}',
                  style: text.labelLarge),
              Text(articles(item['n'] as num), style: text.bodySmall),
              if (item['most_positive'] != null) Text('Highest ${item['most_positive']}', style: text.bodySmall),
              if (item['most_negative'] != item['most_positive'])
                Text('Lowest ${item['most_negative']}', style: text.bodySmall),
              TextButton(onPressed: () => Navigator.pushNamed(context, '/stocks'), child: const Text('All markets')),
            ]),
            LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              return Column(children: [
                StockHeader(wide: wide, show_sector: false),
                for (final stock in stocks)
                  if (stock['sector'] == name) ...[
                    StockRow(stock as Map<String, dynamic>,
                        key: ValueKey(stock['ticker']),
                        live: live[stock['ticker']] as Map<String, dynamic>?,
                        wide: wide,
                        show_sector: false),
                  ],
              ]);
            }),
          ]);
        },
      ),
    ]);
  }
}
