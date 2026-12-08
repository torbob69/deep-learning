import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

// contoh karangan tanpa nama perusahaan, supaya tidak terbaca sebagai berita sungguhan
const example_headlines = [
  'Chipmaker shares slump after export restrictions widen',
  'Retailer beats quarterly profit estimates and raises outlook',
  'Carmaker schedules annual shareholder meeting',
];

class HeadlineCheckPage extends StatefulWidget {
  const HeadlineCheckPage({super.key});

  @override
  State<HeadlineCheckPage> createState() => _HeadlineCheckPageState();
}

class _HeadlineCheckPageState extends State<HeadlineCheckPage> {
  final input = TextEditingController();
  String? ticker;
  Map<String, dynamic>? result;
  Object? error;
  var busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> check() async {
    final headline = input.text.trim();
    if (headline.isEmpty) {
      setState(() => error = 'Type or paste a headline first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final response =
          await Api.post('/headline/check', {'text': headline, 'ticker': ?ticker, 'client_id': Api.client_id});
      if (mounted) setState(() => result = response as Map<String, dynamic>);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      const PageTitle('Headline Check'),
      _columns(context),
    ]);
  }

  Widget _columns(BuildContext context) {
    return Columns(left_flex: 3, right_flex: 2, left: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Field(
            'Headline, in English',
            child: TextField(
              controller: input,
              maxLength: 300,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(hintText: 'Paste one headline'),
            ),
          ),
          Field(
            'Related stock (optional)',
            child: Loader<List<dynamic>>(
              load: Api.stocks,
              builder: (context, stocks) => TickerField(
                  stocks: stocks, value: ticker, optional: true, on_selected: (value) => ticker = value),
            ),
          ),
          FilledButton(onPressed: busy ? null : check, child: Text(busy ? 'Scoring…' : 'Check sentiment')),
          if (error != null) ErrorBox(error!),
        ]),
      ),
    ], right: [
      if (busy)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))),
      if (result == null && !busy)
        Panel(
          title: 'Examples to try',
          subtitle: 'Made up, not real news. Tap one to score it.',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final headline in example_headlines)
              Tappable(
                on_tap: () {
                  input.text = headline;
                  check();
                },
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(headline)),
              ),
          ]),
        ),
      if (result == null && !busy)
        const Panel(
          title: 'What you get back',
          child: Text('A score from −1 to +1, the label the model chose with the probability of each, and, if you pick '
              'a stock, how the headline would move that stock’s score today.'),
        ),
      if (result != null) _result(context, result!),
    ]);
  }

  Widget _result(BuildContext context, Map<String, dynamic> data) {
    final text = Theme.of(context).textTheme;
    final probs = data['probs'] as Map<String, dynamic>;
    final stock = data['stock'] as Map<String, dynamic>?;
    return Semantics(
      liveRegion: true,
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Text(sentiment_labels[data['label']]!,
              style: text.headlineLarge!.copyWith(color: sentiment_color(data['label'] as String?))),
          for (final label in ['positive', 'neutral', 'negative'])
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: border))),
              child: Row(children: [
                Expanded(
                    child: Text(sentiment_labels[label]!,
                        style: TextStyle(color: label == data['label'] ? ink : muted))),
                Text(percent(probs[label] as num),
                    style: TextStyle(fontFeatures: tabular, color: label == data['label'] ? ink : muted)),
              ]),
            ),
          Wrap(spacing: 32, runSpacing: 12, children: [
            Metric('Score (−1 to +1)', score(data['score'] as num)),
            Metric('Model confidence', percent(data['confidence'] as num)),
            Metric('Inference time', '${data['inference_ms']} ms'),
          ]),
          if (stock != null) ...[
            const Divider(),
            Text('Effect on sentiment for ${stock['ticker']}', style: text.titleMedium),
            Wrap(spacing: 32, runSpacing: 12, children: [
              Metric('Today', score(stock['s_today'] as num),
                  note: articles(stock['n_today'] as num)),
              Metric('With this headline', score(stock['s_with_headline'] as num)),
            ]),
          ],
        ]),
      ),
    );
  }
}
