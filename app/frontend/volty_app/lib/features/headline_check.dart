import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';
import '../widgets/skeleton.dart';

// contoh karangan tanpa nama perusahaan, supaya tidak terbaca sebagai berita sungguhan
const example_headlines = [
  'Chipmaker shares slump after export restrictions widen',
  'Retailer beats quarterly profit estimates and raises outlook',
  'Carmaker schedules annual shareholder meeting',
];

const _classes = ['positive', 'neutral', 'negative'];

// jeda sengaja supaya tidak bisa dikirim bertubi-tubi: lama minimum "membaca", lalu jeda sebelum kirim lagi
const reading_time = Duration(milliseconds: 1500);
const cooldown_seconds = 3;

/// Menulis di kiri, bacaan model di kanan. Sebelum ada hasil, contoh karangan menempati tempat hasil.
class HeadlineCheckPage extends StatefulWidget {
  const HeadlineCheckPage({super.key});

  @override
  State<HeadlineCheckPage> createState() => _HeadlineCheckPageState();
}

class _HeadlineCheckPageState extends State<HeadlineCheckPage> {
  final input = TextEditingController();
  // contoh berpindah kolom setelah dinilai; key menjaga fokus papan ketiknya
  final examples_key = GlobalKey();
  var writing = false;
  String? ticker;
  Map<String, dynamic>? result;
  // teks yang menghasilkan `result`; isian bisa sudah diubah sesudahnya
  String? scored;
  Object? error;
  var busy = false;
  var wait = 0;
  Timer? cooldown;

  bool get locked => busy || wait > 0;

  @override
  void dispose() {
    cooldown?.cancel();
    input.dispose();
    super.dispose();
  }

  Future<void> check() async {
    // contoh dan pintasan papan ketik tidak ikut mati bersama tombol
    if (locked) return;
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
      final answers = await Future.wait<dynamic>([
        Api.post('/headline/check', {'text': headline, 'ticker': ?ticker, 'client_id': Api.client_id}),
        Future<void>.delayed(reading_time),
      ]);
      if (mounted) {
        setState(() {
          result = answers.first as Map<String, dynamic>;
          scored = headline;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      wait = cooldown_seconds;
    });
    cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (wait <= 1) timer.cancel();
      setState(() => wait--);
    });
  }

  void try_example(String headline) {
    if (locked) return;
    input.text = headline;
    check();
    // di satu kolom daftar contoh ada di bawah hasil; bawa pembaca kembali ke hasilnya
    Scrollable.maybeOf(context)?.position.animateTo(0,
        duration: MediaQuery.disableAnimationsOf(context) ? const Duration(milliseconds: 1) : const Duration(milliseconds: 220),
        curve: Curves.easeOutQuart);
  }

  @override
  Widget build(BuildContext context) {
    final showing = busy || result != null;
    final examples = KeyedSubtree(key: examples_key, child: _examples(context));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      const PageTitle('Headline Check'),
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 860) {
          return Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _composer(context),
                const SizedBox(height: 32),
                _reading(context),
                if (showing) const SizedBox(height: 40),
                examples,
              ]),
            ),
          );
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 56, children: [
          Expanded(
            flex: 11,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 40, children: [
              _composer(context),
              if (showing) examples,
            ]),
          ),
          Expanded(
            flex: 9,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _reading(context),
              if (!showing) examples,
            ]),
          ),
        ]);
      }),
    ]);
  }

  /// Judul kolom dan satu baris keterangan; sama di kedua kolom supaya isinya mulai segaris.
  Widget _heading(BuildContext context, String title, String note) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(header: true, child: Text(title, style: text.titleLarge)),
      Text(note, style: text.bodySmall),
      const SizedBox(height: 12),
    ]);
  }

  /// Satu bidang tulis: judul, saham terkait, dan tombol kirim berada di permukaan yang sama.
  Widget _composer(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final platform = defaultTargetPlatform;
    final touch = platform == TargetPlatform.android || platform == TargetPlatform.iOS;
    final shortcut = platform == TargetPlatform.macOS ? 'Cmd + Enter' : 'Ctrl + Enter';
    final size = MediaQuery.sizeOf(context).width < 500 ? size_heading : size_title;

    final area = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => writing = value),
      child: Semantics(
        label: 'Headline, in English',
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder: (context, value, _) {
            // warna sentimen hanya selama isian masih sama dengan yang dinilai
            final tone = result != null && value.text.trim() == scored ? sentiment_color(result!['label'] as String?) : ink;
            return TextField(
              controller: input,
              // tanpa placeholder, kursor yang sudah berkedip menunjukkan tempat mengetik; di HP papan ketik tidak dipaksa terbuka
              autofocus: !touch,
              maxLength: 300,
              minLines: 4,
              maxLines: 8,
              buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
              style: display_style(size, weight: title_weight, color: tone).copyWith(height: 1.4),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
              ),
            );
          },
        ),
      ),
    );

    final notes = ValueListenableBuilder<TextEditingValue>(
      valueListenable: input,
      builder: (context, value, _) {
        if (!example_headlines.contains(value.text.trim())) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Made-up example, not real news', style: text.bodySmall),
        );
      },
    );

    // hitungan huruf baru muncul setelah ada yang diketik
    final meta = ValueListenableBuilder<TextEditingValue>(
      valueListenable: input,
      // dua teks terpisah: kalau sempit, pindah baris di antaranya, bukan di tengah "Ctrl + Enter"
      builder: (context, value, _) {
        final style = text.bodySmall!.copyWith(fontFeatures: tabular);
        return Wrap(alignment: WrapAlignment.end, spacing: 12, children: [
          if (value.text.isNotEmpty) Text('${value.text.characters.length}/300', style: style),
          if (!touch) Text(shortcut, style: style),
        ]);
      },
    );

    final stock = Field(
      'Related stock (optional)',
      child: Loader<List<dynamic>>(
        skeleton: Skeleton.block(40),
        load: Api.stocks,
        builder: (context, stocks) =>
            TickerField(stocks: stocks, value: ticker, optional: true, on_selected: (value) => ticker = value),
      ),
    );
    final button = FilledButton(
        onPressed: locked ? null : check,
        child: Text(busy ? 'Reading…' : wait > 0 ? 'Wait ${wait}s' : 'Check sentiment',
            style: const TextStyle(fontFeatures: tabular)));

    return CallbackShortcuts(
      bindings: {
        for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter]) ...{
          SingleActivator(key, control: true): check,
          SingleActivator(key, meta: true): check,
        },
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _heading(context, 'Headline, in English', 'One headline, up to 300 characters.'),
        Container(
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(radius)),
          // garis digambar di atas isi, supaya fokus tidak menggeser tata letak
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: writing ? primary_strong : border, width: writing ? 1.5 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            area,
            notes,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: LayoutBuilder(builder: (context, constraints) {
                if (constraints.maxWidth < 480) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    stock,
                    button,
                    if (!touch) meta,
                  ]);
                }
                // setinggi DropdownMenu supaya tombol berada di garis tengah yang sama
                return Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 12, children: [
                  SizedBox(width: 180, child: stock),
                  Expanded(child: SizedBox(height: 56, child: Align(alignment: Alignment.centerRight, child: meta))),
                  SizedBox(height: 56, child: Center(child: button)),
                ]);
              }),
            ),
          ]),
        ),
        if (error != null) ErrorBox(error!, on_retry: error is String || locked ? null : check),
      ]),
    );
  }

  /// Kosong sampai ada yang bisa dilaporkan: tidak ada tempat angka sebelum angkanya ada.
  Widget _reading(BuildContext context) {
    final data = result;
    final Widget child;
    if (data != null) {
      child = FadeIn(key: ObjectKey(data), child: _figures(context, data));
    } else if (busy) {
      child = _reading_words(context);
    } else {
      child = const SizedBox.shrink();
    }
    return Semantics(container: true, liveRegion: true, child: child);
  }

  /// Kata-kata judul menyala berurutan selama jeda, seolah dibaca satu per satu.
  Widget _reading_words(BuildContext context) {
    final words = input.text.trim().split(RegExp(r'\s+'));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      Text('Reading the headline', style: Theme.of(context).textTheme.bodySmall),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : reading_time,
        builder: (context, read, _) => Text.rich(
          TextSpan(children: [
            for (final (index, word) in words.indexed)
              TextSpan(
                  text: '$word ',
                  style: TextStyle(color: index < read * words.length ? ink : muted.withValues(alpha: 0.35))),
          ]),
          style: display_style(size_title),
        ),
      ),
    ]);
  }

  Widget _figures(BuildContext context, Map<String, dynamic> data) {
    final text = Theme.of(context).textTheme;
    final label = data['label'] as String?;
    final tone = sentiment_color(label);
    final probs = data['probs'] as Map<String, dynamic>;
    final stock = data['stock'] as Map<String, dynamic>?;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _earlier_headline(context, tone),
      Text('Sentiment score, −1 to +1', style: text.bodySmall),
      const SizedBox(height: 4),
      Wrap(spacing: 12, children: [
        Text(sentiment_labels[label]!, style: display_style(size_hero, color: tone)),
        Text(score(data['score'] as num), style: display_style(size_hero, color: tone)),
      ]),
      const SizedBox(height: 24),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          for (final name in _classes)
            Expanded(
              child: MergeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sentiment_labels[name]!, style: text.labelSmall!.copyWith(color: name == label ? ink : muted)),
                  Text(percent(probs[name] as num), style: display_style(size_title, color: name == label ? ink : muted)),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 24, runSpacing: 4, children: [
        _fact(context, 'Model confidence', percent(data['confidence'] as num)),
        _fact(context, 'Inference time', '${data['inference_ms']} ms'),
      ]),
      if (stock != null) ...[const SizedBox(height: 40), _stock_effect(context, stock)],
    ]);
  }

  /// Muncul hanya kalau isian sudah diubah: angka di bawah masih milik judul yang lama.
  Widget _earlier_headline(BuildContext context, Color tone) {
    final text = Theme.of(context).textTheme;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: input,
      builder: (context, value, _) {
        if (value.text.trim() == scored) return const SizedBox.shrink();
        final made_up = example_headlines.contains(scored);
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Text(made_up ? 'Result for this made-up example' : 'Result for the text before your edit', style: text.bodySmall),
            Text(scored!, style: text.titleLarge!.copyWith(fontWeight: FontWeight.w500, height: 1.45, color: tone)),
          ]),
        );
      },
    );
  }

  Widget _fact(BuildContext context, String name, String value) {
    final text = Theme.of(context).textTheme;
    return Text.rich(TextSpan(style: text.bodySmall, children: [
      TextSpan(text: '$name  '),
      TextSpan(text: value, style: text.labelMedium!.copyWith(fontFeatures: tabular)),
    ]));
  }

  Widget _stock_effect(BuildContext context, Map<String, dynamic> stock) {
    final text = Theme.of(context).textTheme;
    final name = stock['ticker'] as String;
    Widget side(String label, num value) => MergeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: text.bodySmall),
            Text(score(value), style: display_style(size_title)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      Row(spacing: 10, children: [
        StockLogo(name, size: 32),
        Flexible(child: Semantics(header: true, child: Text('Effect on sentiment for $name', style: text.titleLarge))),
      ]),
      Wrap(spacing: 20, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
        side('Today · ${articles(stock['n_today'] as num)}', stock['s_today'] as num),
        const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Icon(Icons.arrow_forward, size: 18, color: muted, semanticLabel: 'becomes')),
        side('With this headline', stock['s_with_headline'] as num),
      ]),
    ]);
  }

  Widget _examples(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(context, 'Made-up examples', 'Not real news. Pick one to score it.'),
      for (final headline in example_headlines)
        // digeser selebar bantalannya: teks segaris dengan judul, latar hover tetap punya ruang
        Transform.translate(
          offset: const Offset(-12, 0),
          child: Tappable(
            on_tap: () => try_example(headline),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: locked ? 0.45 : 1,
              child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(headline, style: text.titleLarge!.copyWith(fontWeight: FontWeight.w500, height: 1.45)),
              ),
            ),
          ),
        ),
    ]);
  }
}
