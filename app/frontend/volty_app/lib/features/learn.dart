import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/common.dart';

// Sumber: app/PLAN.md bagian 6 dan 10, experiment/app_eval/RESULTS.md. Jangan menambah angka tanpa sumber.
// String = paragraf, List = baris istilah dan penjelasannya
const _topics = <(String, List<Object>)>[
  (
    'News sentiment',
    [
      'A DeBERTa-v3-base model, fine-tuned by our team, scores each English headline from −1 (negative) to +1 (positive).',
      'The daily score of a stock is the average of its relevant headlines, weighted by model confidence. A day runs from '
          '09:00 to 09:00 New York time.',
      'A stock’s daily and 8-hour sentiment is coloured and named by its score:',
      [('Positive', 'at +0.15 or higher'), ('Negative', 'at −0.15 or lower'), ('Neutral', 'in between')],
      'A single headline in the news list takes the colour of the model’s own label instead, so a headline scored '
          '−0.30 can still be neutral.',
    ],
  ),
  (
    'Volatility and price range',
    [
      'Volatility is how much a price moves, not which way. Chronos-2 forecasts it from past volatility and daily sentiment, '
          'and a weekly correction factor (κ) removes its downward bias.',
      'The price range says where the price will likely be. It assumes no direction.',
      'In our check on app data (12 Jan to early Dec 2026), starting each range from the close before the forecast, '
          'the 80% range contained the real price 82–86% of the time and '
          'the 95% range about 94–96%. The windows overlap and stocks move together, so treat these as indicative.',
    ],
  ),
  (
    'Stop-loss',
    [
      'A stop-loss is a price at which you would sell to limit a loss. The distance is a multiple of the expected 1-week '
          'movement: 1.5 (conservative), 2.0 (moderate), or 2.5 (aggressive), kept between 3% and 25%.',
      'The hit chance comes from a 1-month simulation. It is an estimate, not a promise.',
    ],
  ),
  (
    'Portfolio simulator',
    [
      'The simulator replays blocks of real past days, scaled to today’s volatility forecast, 5,000 times.',
      [
        ('Chance of loss', 'share of scenarios ending below your starting value.'),
        ('VaR 95%', 'the loss at the line where only 5% of scenarios are worse.'),
        ('CVaR 95%', 'the average loss within those worst 5%.'),
        ('Max drawdown', 'the largest fall from a peak, median of all scenarios.'),
      ],
      'In our check the simulated ranges were wider than needed, so it tends to overstate risk.',
    ],
  ),
  (
    'Limitations',
    [
      'This app is not investment advice and does not place orders.',
      'The forecast is made once a day, so news after 09:00 New York only affects tomorrow’s forecast.',
      'The sentiment model was not trained on this exact kind of headline and can be wrong.',
      'Price direction is not predicted. Extreme events can be underestimated. Values are in USD and ignore '
          'USD/IDR currency risk. Free price data can be delayed.',
    ],
  ),
];

/// Semua topik tampil sekaligus; tidak ada yang tersembunyi di balik klik.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const PageTitle('How it works'),
      const SizedBox(height: 24),
      for (final (title, blocks) in _topics) _Topic(title, blocks),
    ]);
  }
}

/// Judul di kolom kiri supaya topik bisa dipindai; di layar sempit judul di atas isi.
class _Topic extends StatelessWidget {
  const _Topic(this.title, this.blocks);

  final String title;
  final List<Object> blocks;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heading = Semantics(header: true, child: Text(title, style: text.titleLarge));
    // dibatasi supaya panjang baris tetap enak dibaca (sekitar 75 huruf)
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        for (final block in blocks)
          if (block is List<(String, String)>) _Terms(block) else Text(block as String, style: text.bodyMedium),
      ]),
    );
    return Container(
      padding: const EdgeInsets.only(top: 24, bottom: 40),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: border))),
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 780) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [heading, content]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 32, children: [
          SizedBox(width: 280, child: heading),
          Flexible(child: content),
        ]);
      }),
    );
  }
}

class _Terms extends StatelessWidget {
  const _Terms(this.rows);

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = text.bodyMedium;
    final name = text.titleMedium!.copyWith(height: style!.height);
    return LayoutBuilder(builder: (context, constraints) {
      final stacked = constraints.maxWidth < 420;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (term, meaning) in rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
            child: MergeSemantics(
              child: stacked
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                      Text(term, style: name),
                      Text(meaning, style: style),
                    ])
                  : Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                      SizedBox(width: 140, child: Text(term, style: name)),
                      Expanded(child: Text(meaning, style: style)),
                    ]),
            ),
          ),
      ]);
    });
  }
}
