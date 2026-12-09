import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/skeleton.dart';

const _count = 10;

/// Papan peringkat: naik, turun, paling volatil, paling tenang.
class MoversPage extends StatefulWidget {
  const MoversPage({super.key});

  @override
  State<MoversPage> createState() => _MoversPageState();
}

class _MoversPageState extends State<MoversPage> {
  var losers = false;
  var calmest = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        const PageTitle('Movers'),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 24,
                children: [price_board(), volatility_board()],
              );
            }
            // tabel harga lebih lebar karena kolomnya lebih banyak
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 32,
              children: [
                Expanded(flex: 3, child: price_board()),
                Expanded(flex: 2, child: volatility_board()),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget board(List<(String, bool, VoidCallback)> tabs, Widget table) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Wrap(children: [for (final (label, selected, on_tap) in tabs) TextTab(label, selected: selected, on_tap: on_tap)]),
        table,
      ],
    ),
  );

  Widget price_board() => board(
    [
      ('Top gainers', !losers, () => setState(() => losers = false)),
      ('Top losers', losers, () => setState(() => losers = true)),
    ],
    Loader<List<Quote>>(
      skeleton: Skeleton.rows(8),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(builder: (context) {
        final sorted = [...quotes]..sort((a, b) => b.change.compareTo(a.change));
        final shown = (losers ? sorted.reversed : sorted).take(_count);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 520;
            final price = Theme.of(context).textTheme.bodyMedium!.copyWith(fontFeatures: tabular);
            return _RankTable(
              columns: [
                if (wide) ...[('1 month', null), ('Last', 84)],
                ('1 day', 76),
              ],
              rows: [
                for (final quote in shown)
                  (
                    quote.ticker,
                    [
                      if (wide) ...[
                        Sparkline(quote.closes, muted, height: 28),
                        Text(usd(quote.close), style: price),
                        ChangeText(quote.change),
                      ] else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [ChangeText(quote.change), Text(usd(quote.close), style: price)],
                        ),
                    ],
                  ),
              ],
            );
          },
          ),
          const LiveNote(),
        ]);
      }),
    ),
  );

  Widget volatility_board() => board(
    [
      ('Most volatile', !calmest, () => setState(() => calmest = false)),
      ('Calmest', calmest, () => setState(() => calmest = true)),
    ],
    Loader<List<(String, double, String?)>>(
      skeleton: Skeleton.rows(8),
      load: load_volatility,
      builder: (context, rows) => LayoutBuilder(
        builder: (context, constraints) {
          final roomy = constraints.maxWidth >= 360;
          final shown = (calmest ? rows.reversed : rows).take(_count).toList();
          // kolom yang isinya sama di semua baris diganti satu kalimat
          final same = shown.map((row) => row.$3).toSet().length == 1 ? shown.first.$3 : null;
          final table = _RankTable(
            columns: [if (same == null) ('vs 1 year', 64), (roomy ? 'Est. daily vol.' : 'Est. vol.', roomy ? 100 : 64)],
            rows: [
              for (final (ticker, sigma, level) in shown)
                (
                  ticker,
                  [
                    if (same == null) Text(level ?? '–', style: Theme.of(context).textTheme.bodyMedium),
                    Text(percent(sigma, 2), style: display_style(size_body)),
                  ],
                ),
            ],
          );
          if (same == null) return table;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
              child: Text('All $same compared with their own past year', style: Theme.of(context).textTheme.bodySmall),
            ),
            table,
          ]);
        },
      ),
    ),
  );
}

/// Tabel peringkat. Kolom tanpa lebar (null) mengisi sisa ruang, dipakai untuk sparkline.
class _RankTable extends StatelessWidget {
  const _RankTable({required this.columns, required this.rows});

  final List<(String, double?)> columns;
  final List<(String, List<Widget>)> rows;

  Widget line(Widget rank, Widget stock, List<Widget> cells) => Padding(
    // 10 menyamakan tepi tabel dengan teks tab di atasnya
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Row(
      spacing: 8,
      children: [
        SizedBox(width: 20, child: rank),
        Expanded(flex: 3, child: stock),
        for (final (index, cell) in cells.indexed)
          if (columns[index].$2 case final width?)
            SizedBox(
              width: width,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: cell),
            )
          else
            Expanded(flex: 2, child: cell),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(Text('#', style: text.labelSmall), Text('Symbol', style: text.labelSmall), [
          for (final (label, _) in columns) Text(label, style: text.labelSmall),
        ]),
        for (final (index, (ticker, cells)) in rows.indexed) ...[
          Tappable(
            on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
            hover: primary_soft,
            child: line(
              Text('${index + 1}', maxLines: 1, softWrap: false, style: display_style(size_meta, color: muted)),
              Row(
                spacing: 10,
                children: [
                  StockLogo(ticker, size: 30),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ticker, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                        Text(
                          Api.directory[ticker]?['name'] as String? ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              cells,
            ),
          ),
        ],
      ],
    );
  }
}
