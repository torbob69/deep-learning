import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/history.dart' show bleed;
import '../widgets/logo.dart';
import '../widgets/market.dart';
import '../widgets/price_chart.dart' show compact;
import '../widgets/skeleton.dart';

const _count = 10;

/// Papan peringkat: naik, turun, paling volatil, paling tenang.
class MoversBoards extends StatefulWidget {
  const MoversBoards({super.key});

  @override
  State<MoversBoards> createState() => _MoversBoardsState();
}

class _MoversBoardsState extends State<MoversBoards> {
  var board_sort = 'gainers';
  var calmest = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return WDiv(
            className: 'flex flex-col items-stretch gap-6',
            children: [price_board(), volatility_board()],
          );
        }
        // tabel harga lebih lebar karena kolomnya lebih banyak
        return WDiv(
          className: 'flex items-start gap-8',
          children: [
            WDiv(className: 'flex-3', child: price_board()),
            WDiv(className: 'flex-2', child: volatility_board()),
          ],
        );
      },
    );
  }

  // no Panel here: its top padding would put these tabs lower than the sector tabs of All stocks
  Widget board(List<(String, bool, VoidCallback)> tabs, Widget table) => Material(
    type: MaterialType.transparency,
    child: WDiv(
      className: 'flex flex-col items-stretch gap-1',
      children: [
        TabsEdge(
          child: WDiv(
            className: 'wrap',
            children: [for (final (label, selected, on_tap) in tabs) TextTab(label, selected: selected, on_tap: on_tap)],
          ),
        ),
        table,
      ],
    ),
  );

  Widget price_board() => board(
    [
      ('Top gainers', board_sort == 'gainers', () => setState(() => board_sort = 'gainers')),
      ('Top losers', board_sort == 'losers', () => setState(() => board_sort = 'losers')),
      ('Most active', board_sort == 'active', () {
        setState(() => board_sort = 'active');
        LivePrices.load();
      }),
    ],
    Loader<List<Quote>>(
      skeleton: Skeleton.rows(8),
      load: load_live_quotes,
      builder: (context, quotes) => LiveBuilder(builder: (context) {
        final active = board_sort == 'active';
        final sorted = [...quotes];
        if (active) {
          sorted.sort((a, b) => (b.live?.volume ?? -1).compareTo(a.live?.volume ?? -1));
        } else {
          sorted.sort((a, b) => b.change.compareTo(a.change));
        }
        final shown = (board_sort == 'losers' ? sorted.reversed : sorted).take(_count);
        return WDiv(className: 'flex flex-col items-stretch gap-2', children: [
          LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 520;
            Widget price(String value) =>
                WText(value, className: 'font-sans text-body text-ink', textStyle: const TextStyle(fontFeatures: tabular));
            return _RankTable(
              columns: [
                if (wide) ...[('1 month', null), ('Last', 84)],
                if (active) ('IEX volume', 84),
                ('1 day', 76),
              ],
              rows: [
                for (final quote in shown)
                  (
                    quote.ticker,
                    [
                      if (wide) ...[
                        Sparkline(quote.closes, muted, height: 28),
                        price(usd(quote.close)),
                        if (active) price(quote.live?.volume == null ? '–' : compact(quote.live!.volume!)),
                        ChangeText(quote.change),
                      ] else ...[
                        if (active) price(quote.live?.volume == null ? '–' : compact(quote.live!.volume!)),
                        WDiv(
                          className: 'flex flex-col items-end',
                          children: [ChangeText(quote.change), price(usd(quote.close))],
                        ),
                      ],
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
                    if (same == null) WText(level ?? '–', className: 'font-sans text-body text-ink'),
                    WText(percent(sigma, 2),
                        className: 'font-sans text-body font-medium text-ink',
                        textStyle: TextStyle(fontFeatures: tabular, letterSpacing: tracking(size_body))),
                  ],
                ),
            ],
          );
          if (same == null) return table;
          return WDiv(className: 'flex flex-col items-stretch', children: [
            WDiv(
              className: 'pb-1',
              child: WText('All $same compared with their own past year', className: 'font-sans text-meta text-muted'),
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

  Widget line(Widget rank, Widget stock, List<Widget> cells, {bool padded = true}) => WDiv(
    // baris diberi 10 di dalam area hover yang melebar, jadi isinya sejajar dengan judul dan teks tab
    className: padded ? 'px-[10px] py-2' : 'py-2',
    child: WDiv(
      className: 'flex items-center gap-2',
      children: [
        WDiv(className: 'w-5', child: rank),
        WDiv(className: 'flex-3', child: stock),
        for (final (index, cell) in cells.indexed)
          if (columns[index].$2 case final width?)
            SizedBox(
              width: width,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: cell),
            )
          else
            WDiv(className: 'flex-2', child: cell),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'flex flex-col items-stretch',
      children: [
        line(WText('#', className: 'font-sans text-meta font-medium text-muted'), WText('Symbol', className: 'font-sans text-meta font-medium text-muted'), [
          for (final (label, _) in columns) WText(label, className: 'font-sans text-meta font-medium text-muted'),
        ], padded: false),
        for (final (index, (ticker, cells)) in rows.indexed) ...[
          bleed(
            Tappable(
            on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
            hover: primary_soft,
            child: line(
              WText(
                '${index + 1}',
                className: 'font-sans text-meta font-medium text-muted truncate',
                textStyle: TextStyle(fontFeatures: tabular, letterSpacing: tracking(size_meta)),
              ),
              WDiv(
                className: 'flex items-center gap-[10px]',
                children: [
                  StockLogo(ticker, size: 30),
                  WDiv(
                    className: 'flex-1 flex flex-col items-start',
                    children: [
                      WText(ticker, className: 'font-sans text-body font-medium text-ink truncate'),
                      WText(Api.directory[ticker]?['name'] as String? ?? '', className: 'font-sans text-meta text-muted truncate'),
                    ],
                  ),
                ],
              ),
              cells,
            ),
          ),
            10,
          ),
        ],
      ],
    );
  }
}
