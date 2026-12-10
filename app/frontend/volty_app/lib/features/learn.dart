import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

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

const _heading_class = 'font-sans text-heading font-medium leading-[22.1] text-ink';
const _body_class = 'font-sans text-body font-normal leading-[22.5] text-ink';
const _term_class = 'font-sans text-body font-medium leading-[22.5] text-ink';
const _subheading_class = 'font-sans text-body font-medium leading-[22.5] text-ink';

/// Halaman lama; isinya sekarang juga tampil di Settings > About volty.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    return WDiv(className: 'flex flex-col items-stretch gap-6', children: const [
      PageTitle('How it works'),
      LearnContent(),
    ]);
  }
}

/// Semua topik tampil sekaligus; tidak ada yang tersembunyi di balik klik.
/// [compact]: di bawah judul bagian lain (Settings), jadi judul topik lebih kecil dan jaraknya lebih rapat.
class LearnContent extends StatelessWidget {
  const LearnContent({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return WDiv(className: compact ? 'flex flex-col items-stretch' : 'flex flex-col items-stretch gap-6', children: [
      for (final (title, blocks) in _topics) _Topic(title, blocks, compact: compact),
    ]);
  }
}

/// Judul di kolom kiri supaya topik bisa dipindai; di layar sempit judul di atas isi.
class _Topic extends StatelessWidget {
  const _Topic(this.title, this.blocks, {this.compact = false});

  final String title;
  final List<Object> blocks;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
        header: true,
        child: compact
            ? WText(title, className: _subheading_class, textStyle: TextStyle(letterSpacing: tracking(size_body)))
            : WText(title, className: _heading_class, textStyle: TextStyle(letterSpacing: tracking(size_heading))));
    // dibatasi supaya panjang baris tetap enak dibaca (sekitar 75 huruf)
    final content = WDiv(className: 'flex flex-col items-stretch gap-4 max-w-[560px]', children: [
      for (final block in blocks)
        if (block is List<(String, String)>)
          _Terms(block)
        else
          WText(block as String, className: _body_class, textStyle: TextStyle(letterSpacing: tracking(size_body))),
    ]);
    return WDiv(
      className: compact ? 'pt-5 pb-3' : 'pt-6 pb-10',
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 780) {
          return WDiv(className: compact ? 'flex flex-col items-start gap-2' : 'flex flex-col items-start gap-4', children: [heading, content]);
        }
        return WDiv(className: 'flex flex-row items-start gap-8', children: [
          WDiv(className: 'w-[280px]', child: heading),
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
    final spacing = TextStyle(letterSpacing: tracking(size_body));
    return LayoutBuilder(builder: (context, constraints) {
      final stacked = constraints.maxWidth < 420;
      return WDiv(className: 'flex flex-col items-stretch', children: [
        for (final (term, meaning) in rows)
          WDiv(
            className: 'py-2',
            child: MergeSemantics(
              child: stacked
                  ? WDiv(className: 'flex flex-col items-start gap-1', children: [
                      WText(term, className: _term_class, textStyle: spacing),
                      WText(meaning, className: _body_class, textStyle: spacing),
                    ])
                  : WDiv(className: 'flex flex-row items-start gap-4', children: [
                      WDiv(className: 'w-[140px]', child: WText(term, className: _term_class, textStyle: spacing)),
                      WDiv(className: 'flex-1', child: WText(meaning, className: _body_class, textStyle: spacing)),
                    ]),
            ),
          ),
      ]);
    });
  }
}
