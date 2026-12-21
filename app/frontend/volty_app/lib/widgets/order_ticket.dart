import 'dart:async';

import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'common.dart';
import 'label_value.dart';
import 'logo.dart';
import 'market.dart';
import 'trade_bird.dart';
import 'trade_delivery.dart';
import 'solar_icon.dart';

const paper_disclaimer =
    'Practice account with virtual money, for education. These are not real trades and not investment advice. '
    'There is no slippage or fee, and prices come from IEX 5-minute bars.';

/// Isian awal tiket order, mis. dari saran stop-loss. Tanpa [qty], order jual mengisi seluruh posisi.
class OrderDraft {
  const OrderDraft({this.side = 'buy', this.type = 'market', this.price, this.qty});

  final String side;
  final String type;
  final double? price;
  final int? qty;
}

String order_summary(Map<String, dynamic> order) {
  final what = '${order['qty']} ${order['ticker']}';
  switch (order['status']) {
    case 'filled':
      final price = usd(order['fill_price'] as num);
      final bar = order['fill_bar_ts'] == null
          ? ''
          : ' (5-minute bar from ${ny_clock(DateTime.parse(order['fill_bar_ts'] as String))} New York)';
      return '${order['side'] == 'buy' ? 'Bought' : 'Sold'} $what at $price$bar.';
    case 'rejected':
      return 'Rejected: ${order['reason']}.';
    case 'cancelled':
      return 'Cancelled: ${order['side']} $what.';
    default:
      if (order['type'] == 'market') return 'Queued: ${order['side']} $what at the next market open.';
      final trigger = order['type'] == 'limit' ? order['limit_price'] : order['stop_price'];
      return 'Waiting: ${order['side']} $what, ${order['type']} ${usd(trigger as num)}.';
  }
}

String _placed_message(Map<String, dynamic> order) {
  if (order['status'] != 'open') return order_summary(order);
  if (order['type'] == 'market') return 'Order queued. ${order_summary(order)}';
  final trigger = order['type'] == 'limit' ? order['limit_price'] : order['stop_price'];
  return 'Order placed, waiting for ${usd(trigger as num)}. ${order['side'] == 'buy' ? 'Buy' : 'Sell'} ${order['qty']} ${order['ticker']}, ${order['type']} order.';
}

enum _Step { kind, amount, review, done }

/// Tiket order seperti aplikasi broker, satu keputusan per layar: tipe, jumlah, tinjau, lalu konfirmasi. [ticker] tetap kalau diisi
/// (halaman saham), kalau tidak ada pemilih saham.
/// Jarak dari tepi tombol Close (44 px) ke ujung kiri goresan X: (44 - 24) / 2 + ruang kosong ikon.
const _close_left_inset = 16.0;

class OrderTicket extends StatefulWidget {
  const OrderTicket(
      {super.key, this.ticker, this.draft, this.on_done, this.on_close, this.title, this.on_cancel, this.close_on_left = false});

  final String? ticker;
  final OrderDraft? draft;

  /// Dipanggil sesudah order terkirim, supaya halaman di belakangnya memuat ulang.
  final VoidCallback? on_done;

  /// Tombol "Done" di akhir; tanpa ini tiket kembali ke isian kosong.
  final VoidCallback? on_close;

  /// Judul halaman di bawah tombol tutup.
  final String? title;

  /// Tombol X di atas judul: keluar dari alur tanpa mengirim order. Tidak tampil di layar hasil.
  final VoidCallback? on_cancel;

  /// Tombol X di kiri (layar sempit) dan bukan di kanan.
  final bool close_on_left;

  @override
  State<OrderTicket> createState() => _OrderTicketState();
}

class _OrderTicketState extends State<OrderTicket> with TickerProviderStateMixin {
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  final amount = TextEditingController();
  var by_amount = false;
  late String? ticker = widget.ticker;
  late var side = widget.draft?.side ?? 'buy';
  late var type = widget.draft?.type ?? 'market';
  late var step = initial_step();
  var busy = false;
  String? message;
  var placed_ok = false;
  Object? error;
  Map<String, dynamic>? account;
  Object? account_error;
  DeliveryController? delivery;
  final stage_key = GlobalKey();
  final bar_key = GlobalKey<TradeStepBarState>();

  @override
  void initState() {
    super.initState();
    apply_draft();
    load_account();
  }

  @override
  void didUpdateWidget(OrderTicket old) {
    super.didUpdateWidget(old);
    if (old.draft != widget.draft) {
      apply_draft();
      fill_quantity();
      step = initial_step();
    }
    if (old.ticker != widget.ticker) ticker = widget.ticker;
  }

  @override
  void dispose() {
    qty.dispose();
    price.dispose();
    amount.dispose();
    delivery?.dispose();
    super.dispose();
  }

  _Step initial_step() => widget.draft?.price != null ? _Step.amount : _Step.kind;

  void apply_draft() {
    final draft = widget.draft;
    if (draft == null) return;
    side = draft.side;
    type = draft.type;
    price.text = draft.price == null ? '' : draft.price!.toStringAsFixed(2);
    if (draft.qty != null) qty.text = '${draft.qty}';
  }

  Future<void> load_account() async {
    try {
      final data = await Paper.account();
      if (!mounted) return;
      setState(() {
        account = data;
        account_error = null;
      });
      fill_quantity();
    } catch (e) {
      if (mounted) setState(() => account_error = e);
    }
  }

  /// Order jual tanpa jumlah dari pemanggil: jumlah awalnya seluruh posisi.
  void fill_quantity() {
    final draft = widget.draft;
    if (draft?.side != 'sell' || draft?.qty != null || ticker == null || step == _Step.review || step == _Step.done) return;
    final held = held_quantity();
    if (held > 0) qty.text = '$held';
  }

  int held_quantity() {
    for (final position in (account?['positions'] as List?) ?? const []) {
      if (position['ticker'] == ticker) return position['qty'] as int;
    }
    return 0;
  }

  double get cash => (account!['cash'] as num).toDouble();

  /// Harga live; kalau belum ada, harga server dari posisi yang dipegang.
  double? last_price() {
    final live = LivePrices.quotes.value[ticker];
    if (live != null) return live.price;
    for (final position in (account?['positions'] as List?) ?? const []) {
      if (position['ticker'] == ticker) return (position['price'] as num).toDouble();
    }
    return null;
  }

  int? shares() {
    final value = by_amount ? amount_shares() : int.tryParse(qty.text.trim());
    return value == null || value < 1 || value > 1000000 ? null : value;
  }

  /// Saham utuh yang terbeli dengan nominal isian; backend hanya menerima saham utuh.
  int? amount_shares() {
    final money = parse_amount(amount.text);
    final reference = reference_price();
    if (money == null || reference == null) return null;
    return (money / reference + 1e-9).floor();
  }

  /// Batas slider nominal: kas saat membeli, nilai posisi saat menjual.
  double? buying_power() {
    if (account == null) return null;
    if (side == 'buy') return cash;
    final reference = reference_price();
    return reference == null ? null : held_quantity() * reference;
  }

  String amount_text(double value) {
    final cents = (value * 100).round();
    return cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);
  }

  void sync_qty_from_amount() {
    if (!by_amount) return;
    final count = amount_shares();
    if (count != null) qty.text = '$count';
  }

  void set_amount(double value) => edit(() {
    amount.text = amount_text(value);
    sync_qty_from_amount();
  });

  void set_mode(bool money) {
    if (money == by_amount) return;
    edit(() {
      if (money) {
        final count = int.tryParse(qty.text.trim());
        final reference = reference_price();
        final carried = count != null && count > 0 && reference != null ? ((count * reference * 100) - 1e-6).ceil() / 100 : null;
        amount.text = carried == null ? '' : amount_text(carried);
      } else {
        final count = amount_shares();
        if (count != null && count >= 1) qty.text = '$count';
      }
      by_amount = money;
    });
  }

  double? entered_price() {
    final value = parse_amount(price.text);
    return value == null || value >= 10000000 ? null : value;
  }

  /// Harga untuk perkiraan: harga isian untuk limit/stop, harga terakhir untuk market.
  double? reference_price() => type == 'market' ? last_price() : entered_price();

  double? estimate() {
    final count = shares();
    final reference = reference_price();
    return count == null || reference == null ? null : count * reference;
  }

  String? validate() {
    if (ticker == null) return 'Choose a stock first.';
    final count = shares();
    if (count == null) return 'Shares must be a whole number from 1 to 1,000,000.';
    if (type != 'market') {
      final name = type == 'limit' ? 'limit' : 'stop';
      if (entered_price() == null) return 'Enter a $name price between 0 and 10 million.';
      if (RegExp(r'\.\d{5,}').hasMatch(price.text)) return 'The $name price can have at most 4 decimals.';
    }
    if (account == null) return null;
    if (side == 'sell') {
      final held = held_quantity();
      if (held == 0) return 'You hold no shares of $ticker to sell.';
      if (count > held) return 'You hold only $held ${held == 1 ? 'share' : 'shares'} of $ticker.';
    } else {
      final total = estimate();
      if (total != null && total > cash) {
        return 'Not enough cash. Need ${usd(total)}, have ${usd(cash)}.';
      }
    }
    return null;
  }

  void review() {
    sync_qty_from_amount();
    final problem = validate();
    setState(() {
      error = problem;
      if (problem == null) step = _Step.review;
    });
  }

  void step_shares(int delta) {
    final next = ((int.tryParse(qty.text.trim()) ?? 0) + delta).clamp(1, 1000000);
    setState(() {
      qty.text = '$next';
      error = null;
    });
  }

  int? max_shares() {
    if (side == 'sell') return held_quantity();
    final reference = reference_price();
    if (reference == null || account == null) return null;
    return (cash / reference + 1e-9).floor().clamp(0, 1000000);
  }

  void set_shares(int count) => edit(() => qty.text = '$count');

  DeliveryController start_delivery(String tag) {
    delivery?.dispose();
    final stage = stage_key.currentContext!.findRenderObject()! as RenderBox;
    final bar = bar_key.currentState!;
    final run = DeliveryController(
      vsync: this,
      calm: calm,
      closed: account != null && account!['market_open'] != true,
      tag: tag,
      buying: side == 'buy',
      stage_size: stage.size,
      perch_review: bar.perch_origin(_Step.review.index, stage),
      perch_done: bar.perch_origin(_Step.done.index, stage),
      on_finish: () {
        if (mounted) setState(() => delivery = null);
      },
    );
    setState(() => delivery = run);
    return run;
  }

  Future<void> confirm() async {
    final amount = entered_price();
    setState(() {
      busy = true;
      error = null;
    });
    final run = start_delivery('$ticker ${shares()}');
    Map<String, dynamic>? order;
    Object? failure;
    try {
      order = await Paper.place({
        'ticker': ticker,
        'side': side,
        'type': type,
        'qty': shares(),
        if (type == 'limit') 'limit_price': amount,
        if (type == 'stop') 'stop_price': amount,
      });
    } catch (e) {
      failure = e;
    }
    if (!mounted) return;
    if (order == null) {
      run.arrive(
        DeliveryOutcome.rejected,
        to_done: false,
        message: ErrorBox(failure!).readable_message,
        show: () => setState(() {
          error = failure;
          busy = false;
        }),
      );
      return;
    }
    final placed = order;
    final accepted = placed['status'] != 'rejected';
    run.arrive(
      accepted ? DeliveryOutcome.delivered : DeliveryOutcome.rejected,
      to_done: true,
      message: accepted ? null : '${placed['reason']}',
      show: () => setState(() {
        message = _placed_message(placed);
        placed_ok = accepted;
        step = _Step.done;
        busy = false;
      }),
    );
    await load_account();
    widget.on_done?.call();
  }

  void finish() {
    if (widget.on_close != null) {
      widget.on_close!();
      return;
    }
    setState(() {
      step = initial_step();
      qty.text = '1';
      amount.text = '';
      message = null;
    });
  }

  void view_portfolio() => Navigator.of(context).pushNamedAndRemoveUntil('/portfolio', (_) => false);

  void edit(VoidCallback change) => setState(() {
    change();
    error = null;
  });

  bool get compact => MediaQuery.sizeOf(context).width < 520;

  bool get calm => MediaQuery.disableAnimationsOf(context);

  Color get side_tone => side == 'buy' ? gain_text : loss_text;

  Widget mode_tab(String label, bool money) {
    final selected = by_amount == money;
    return Semantics(
      selected: selected,
      child: Tappable(
        key: ValueKey(money ? 'mode-amount' : 'mode-shares'),
        on_tap: () => set_mode(money),
        corner: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          child: AnimatedDefaultTextStyle(
            duration: calm ? Duration.zero : const Duration(milliseconds: 150),
            style: TextStyle(
              fontFamily: font_family,
              fontSize: size_body,
              fontWeight: FontWeight.w500,
              letterSpacing: tracking(size_body),
              color: selected ? ink : muted,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  /// Label di bawah ujung slider: batas bawah, lalu "Max" yang bisa diketuk.
  Widget slider_ends(String low, String high, VoidCallback? on_max) {
    final max_link = Tappable(
      on_tap: on_max ?? () {},
      corner: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            WText('Max', className: 'text-meta font-medium text-ink'),
            Text(high, style: display_style(size_meta, color: muted)),
          ],
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Text(low, style: display_style(size_meta, color: muted)),
        ),
        on_max == null ? Opacity(opacity: 0.5, child: max_link) : max_link,
      ],
    );
  }

  Widget shares_slider() {
    final most = max_shares() ?? 0;
    final usable = most >= 2;
    final count = int.tryParse(qty.text.trim()) ?? 1;
    final value = usable ? count.clamp(1, most).toDouble() : 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SideSlider(
          key: const ValueKey('shares-slider'),
          value: value,
          min: 1,
          max: usable ? most.toDouble() : 2,
          divisions: usable && most <= 200 ? most - 1 : null,
          tone: side_tone,
          label: '${value.round()}',
          on_changed: usable ? (next) => set_shares(next.round()) : null,
        ),
        slider_ends('1', most > 0 ? number(most, 0) : '—', most >= 1 ? () => set_shares(most) : null),
      ],
    );
  }

  Widget amount_slider() {
    final power = buying_power() ?? 0;
    final usable = power >= 1;
    final money = parse_amount(amount.text) ?? 0;
    final value = usable ? money.clamp(0, power).toDouble() : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SideSlider(
          key: const ValueKey('amount-slider'),
          value: value,
          min: 0,
          max: usable ? power : 1,
          divisions: null,
          tone: side_tone,
          label: usd(value, 0),
          on_changed: usable ? (next) => set_amount(next >= power - 0.5 ? power : next.floorToDouble()) : null,
        ),
        slider_ends('\$0', power > 0 ? usd(power) : '—', power > 0 ? () => set_amount(power) : null),
      ],
    );
  }

  Widget type_row(String value, String title, String subtitle) => Tappable(
    key: ValueKey('type-$value'),
    on_tap: () => edit(() {
      type = value;
      step = _Step.amount;
    }),
    corner: 10,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            child: WDiv(
              className: 'flex flex-col items-start gap-1',
              children: [
                WText(title, className: 'text-heading font-medium text-ink'),
                WText(subtitle, className: 'text-body text-muted'),
              ],
            ),
          ),
          const SolarIcon('alt-arrow-right', size: 24, color: muted),
        ],
      ),
    ),
  );

  void go_back() => setState(() {
    error = null;
    step = step == _Step.review ? _Step.amount : _Step.kind;
  });

  Widget progress() {
    final index = step.index;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: Align(
            alignment: Alignment.centerLeft,
            child: index == 0 || step == _Step.done
                ? null
                : Tappable(
                    on_tap: go_back,
                    corner: 8,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                      child: Row(
                        spacing: 2,
                        children: [
                          const SolarIcon('alt-arrow-left', size: 22, color: muted),
                          const WText('Back', className: 'text-body text-muted'),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
        TradeStepBar(
          key: bar_key,
          labels: const ['Type', 'Amount', 'Review', 'Done'],
          index: index,
          bird_away: delivery != null && !delivery!.calm,
          complete: step == _Step.done && placed_ok,
          droop: step == _Step.review && error != null,
        ),
      ],
    );
  }

  Widget side_button(String label, String value) => Expanded(
    child: _SideButton(
      key: ValueKey('side-$value'),
      label: label,
      tone: value == 'buy' ? gain : loss,
      text_tone: value == 'buy' ? gain_text : loss_text,
      on_tone: value == 'buy' ? on_gain : on_loss,
      selected: side == value,
      on_tap: () => edit(() => side = value),
    ),
  );

  Widget action_button(String label, VoidCallback? on_pressed) {
    final buying = side == 'buy';
    final style = chunky_style(
      face: buying ? gain : loss,
      edge: buying ? gain_edge : loss_edge,
      foreground: buying ? on_gain : on_loss,
      height: 56,
    );
    return FilledButton(
      style: style.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: font_family, fontSize: size_heading, fontWeight: FontWeight.w500, letterSpacing: tracking(size_heading)),
        ),
      ),
      onPressed: on_pressed,
      child: Text(label),
    );
  }

  Widget step_title(String title) => Semantics(
    header: true,
    child: Text(title, style: display_style(size_title, weight: title_weight)),
  );

  Widget header() {
    final live = LivePrices.quotes.value[ticker];
    final last = last_price();
    final change = live?.change;
    final tone = change == null ? muted : (change >= 0 ? gain_text : loss_text);
    final name = Api.directory[ticker]?['name'] as String? ?? ticker!;
    return WDiv(
      className: 'flex flex-row items-center gap-4',
      children: [
        StockLogo(ticker!, size: compact ? 40 : 48),
        WDiv(
          className: 'flex-1 flex flex-col items-start gap-0.5',
          children: [
            WText(name, className: 'text-heading font-medium text-ink truncate'),
            WText(live == null ? ticker! : '$ticker, ${LivePrices.note_for(live)}', className: 'text-meta text-muted truncate'),
          ],
        ),
        SizedBox(
          width: compact ? 56 : 104,
          height: 36,
          child: FutureBuilder<List<dynamic>>(
            future: Api.month_prices(ticker!),
            builder: (context, snapshot) {
              final closes = <double>[];
              for (final row in snapshot.data ?? const []) {
                closes.add((row['close'] as num).toDouble());
              }
              return Sparkline(closes, tone, height: 36);
            },
          ),
        ),
        WDiv(
          className: 'flex flex-col items-end gap-0.5',
          children: [
            if (last != null) Text(usd(last), style: display_style(compact ? size_heading : size_title)),
            if (change != null)
              Text('${change >= 0 ? '↑' : '↓'} ${percent(change.abs(), 2)}', style: display_style(compact ? size_meta : size_body, color: tone)),
          ],
        ),
      ],
    );
  }

  Widget row(String label, String value, {Color tone = ink, double size = size_heading, bool tight = false}) => WDiv(
    className: tight ? 'flex flex-row items-center gap-3 py-1' : 'flex flex-row items-center gap-3 py-2.5',
    children: [
      WText(label, className: 'text-body text-muted'),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: display_style(size, weight: FontWeight.w400, color: tone),
        ),
      ),
    ],
  );

  Widget summary(List<Widget> rows) => WDiv(className: 'flex flex-col items-stretch', children: rows);

  @override
  Widget build(BuildContext context) {
    return LiveBuilder(
      builder: (context) {
        final market_open = account?['market_open'] == true;
        final closed = account != null && !market_open;
        final body = switch (step) {
          _Step.kind => kind_step(),
          _Step.amount => amount_step(closed),
          _Step.review => review_step(),
          _Step.done => done_step(),
        };
        final working = step != _Step.done;
        final gap = step == _Step.amount ? 14.0 : (compact ? 20.0 : 22.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            if (widget.on_cancel != null || widget.title != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  if (widget.on_cancel != null)
                    Align(
                      alignment: widget.close_on_left ? Alignment.centerLeft : Alignment.centerRight,
                      child: working
                          ? Transform.translate(
                              // on the left the X itself sits flush with the title: the 44 px target pads it by about 16 px
                              offset: widget.close_on_left ? const Offset(-_close_left_inset, 0) : Offset.zero,
                              child: _CloseButton(on_pressed: widget.on_cancel!))
                          : const SizedBox(height: 44),
                    ),
                  if (widget.title != null) PageTitle(widget.title!),
                ],
              ),
            if (widget.ticker == null && step == _Step.kind)
              FutureBuilder<List<dynamic>>(
                future: Api.stocks(),
                builder: (context, snapshot) =>
                    TickerField(stocks: snapshot.data ?? const [], value: ticker, on_selected: (value) => edit(() => ticker = value)),
              ),
            Stack(
              key: stage_key,
              clipBehavior: Clip.none,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [
                    if (ticker != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          DeliveryDim(controller: delivery, low: 0.45, child: header()),
                          progress(),
                        ],
                      ),
                    if (working)
                      DeliveryDim(
                        controller: delivery,
                        low: 0.2,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: compact ? 420 : 470),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: body),
                        ),
                      )
                    else
                      DeliveryDim(
                        controller: delivery,
                        low: 0,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: body),
                      ),
                  ],
                ),
                if (delivery != null && !delivery!.calm) Positioned.fill(child: DeliveryScene(controller: delivery!)),
              ],
            ),
            if (account_error != null) ErrorBox(account_error!, on_retry: load_account),
          ],
        );
      },
    );
  }

  List<Widget> kind_step() => [
    Row(spacing: 12, children: [side_button('Buy', 'buy'), side_button('Sell', 'sell')]),
    WDiv(
      className: 'flex flex-col items-stretch gap-1',
      children: [
        WDiv(className: 'px-3 pb-1', child: const WText('Order type', className: 'text-body text-muted')),
        type_row('market', 'Market', 'At the latest price'),
        type_row('limit', 'Limit', 'Only at your price or better'),
        type_row('stop', 'Stop', 'Triggers when the price reaches yours'),
      ],
    ),
  ];

  Widget share_count() {
    final base = compact ? 52.0 : 60.0;
    return Row(
      spacing: compact ? 12 : 20,
      children: [
        _HoldButton(tooltip: 'Fewer shares', icon: 'minus-circle', on_step: () => step_shares(-1)),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final digits = qty.text.trim().isEmpty ? 3 : qty.text.trim().length;
              final size = (constraints.maxWidth / (digits * 0.64)).clamp(24.0, base);
              return SizedBox(
                height: base * 1.25,
                child: Center(
                  child: TextField(
                    key: const ValueKey('shares'),
                    controller: qty,
                    textAlign: TextAlign.center,
                    style: display_style(size),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Qty',
                      hintStyle: display_style(size_title, color: muted),
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (_) => edit(() {}),
                    onSubmitted: (_) => review(),
                  ),
                ),
              );
            },
          ),
        ),
        _HoldButton(tooltip: 'More shares', icon: 'add-circle', on_step: () => step_shares(1)),
      ],
    );
  }

  Widget amount_figure() {
    final base = compact ? 52.0 : 60.0;
    return SizedBox(
      height: base * 1.25,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final digits = (amount.text.trim().isEmpty ? 1 : amount.text.trim().length) + 1;
          final size = (constraints.maxWidth / (digits * 0.64)).clamp(24.0, base);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('\$', style: display_style(size, color: muted)),
              IntrinsicWidth(
                child: TextField(
                  key: const ValueKey('amount'),
                  controller: amount,
                  style: display_style(size),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    TextInputFormatter.withFunction(
                      (old, next) => RegExp(r'^\d{0,9}(\.\d{0,2})?$').hasMatch(next.text) ? next : old,
                    ),
                  ],
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: display_style(size, color: muted),
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  onChanged: (_) => edit(sync_qty_from_amount),
                  onSubmitted: (_) => review(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Satu baris di bawah nominal: berapa saham utuh yang didapat, atau kenapa belum bisa.
  Widget amount_note() {
    final reference = reference_price();
    final money = parse_amount(amount.text);
    final count = amount_shares();
    var text = 'Enter an amount in dollars';
    var tone = muted;
    List<(String, String)>? preview;
    if (reference == null) {
      text = type == 'market' ? 'Waiting for the latest price' : 'Enter the ${type == 'limit' ? 'limit' : 'stop'} price first';
    } else if (money != null && count != null && count < 1) {
      text = 'Amount is less than one share (${usd(reference)})';
      tone = loss_text;
    } else if (money != null && count != null) {
      final spent = count * reference;
      preview = [
        ('Shares', '≈ ${number(count, 0)}'),
        (side == 'buy' ? 'Cost' : 'Proceeds', usd(spent)),
        if (side == 'buy') ('Cash left', usd(money - spent)),
      ];
    }
    if (preview != null) return LabelValue(preview);
    return Center(
      child: Text(text, textAlign: TextAlign.center, style: display_style(size_body, weight: FontWeight.w400, color: tone)),
    );
  }

  List<Widget> amount_step(bool closed) {
    final held = held_quantity();
    final total = estimate();
    final buying = side == 'buy';
    final limit_or_stop = type == 'limit' ? 'Limit' : 'Stop';
    final amount_count = amount_shares();
    final can_continue = !by_amount || (amount_count != null && amount_count >= 1);
    final title = switch (type) {
      'market' => 'Market order',
      'limit' => 'Limit order',
      _ => 'Stop order',
    };
    return [
      Row(
        children: [
          Expanded(child: step_title(title)),
          mode_tab('Shares', false),
          mode_tab('Amount', true),
        ],
      ),
      if (type != 'market')
        TextField(
          key: const ValueKey('price'),
          controller: price,
          style: display_style(size_title),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: '$limit_or_stop price per share',
            hintStyle: display_style(size_heading, color: muted),
            prefixText: '\$ ',
            prefixStyle: display_style(size_title, color: muted),
            filled: false,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: const UnderlineInputBorder(borderSide: BorderSide(color: border)),
            enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: border)),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: primary_strong, width: 1.5)),
          ),
          onChanged: (_) => edit(sync_qty_from_amount),
          onSubmitted: (_) => review(),
        ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (by_amount) ...[
            amount_figure(),
            const SizedBox(height: 4),
            amount_note(),
          ] else ...[
            share_count(),
            const SizedBox(height: 4),
            const Center(child: WText('shares', className: 'text-body text-muted')),
          ],
          by_amount ? amount_slider() : shares_slider(),
        ],
      ),
      WDiv(
        className: 'flex flex-col items-stretch',
        children: [
          WDiv(
            className: 'flex flex-row items-center gap-3 py-1',
            children: [
              WText(buying ? 'Estimated cost' : 'Estimated proceeds', className: 'text-body text-muted'),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: total ?? 0),
                  duration: calm ? Duration.zero : const Duration(milliseconds: 200),
                  curve: Curves.easeOutQuart,
                  builder: (context, value, _) =>
                      Text(total == null ? '—' : usd(value), textAlign: TextAlign.right, style: display_style(compact ? size_title : size_hero)),
                ),
              ),
            ],
          ),
          if (account != null)
            row(buying ? 'Available cash' : 'You hold', buying ? usd(cash) : '$held ${held == 1 ? 'share' : 'shares'}', tight: true),
        ],
      ),
      if (error != null) ErrorBox(error!),
      action_button('Next', can_continue ? review : null),
      if (closed) const WText('Fills at the next open, 09:30 New York.', className: 'text-body text-muted text-center'),
    ];
  }

  List<Widget> review_step() {
    final total = estimate();
    final buying = side == 'buy';
    final trigger = entered_price();
    final what = switch (type) {
      'market' => 'Market',
      'limit' => 'Limit at ${usd(trigger!)}',
      _ => 'Stop at ${usd(trigger!)}',
    };
    return [
      step_title('Review order'),
      summary([
        row('Action', buying ? 'Buy' : 'Sell', tone: buying ? gain_text : loss_text),
        row('Order type', what),
        row('Shares', '${shares()}'),
        row('Price', type == 'market' ? (last_price() == null ? 'Latest price' : usd(last_price()!)) : usd(trigger!)),
        if (total != null) row(buying ? 'Estimated cost' : 'Estimated proceeds', usd(total), size: compact ? size_title : size_hero),
      ]),
      const WText(paper_disclaimer, className: 'text-meta text-muted'),
      if (error != null) ErrorBox(error!),
      action_button(busy ? 'Placing…' : 'Confirm', busy ? null : confirm),
    ];
  }

  List<Widget> done_step() => [
    Semantics(
      liveRegion: true,
      child: WDiv(
        className: 'flex flex-col items-center gap-5 py-6',
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: placed_ok ? gain : surface_violet,
              border: Border.all(color: placed_ok ? gain_text : border),
            ),
            child: SolarIcon(placed_ok ? 'check-circle' : 'danger-circle', color: placed_ok ? gain_text : muted, size: 34),
          ),
          Text(message ?? '', textAlign: TextAlign.center, style: display_style(compact ? size_heading : size_title, weight: title_weight)),
        ],
      ),
    ),
    FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      onPressed: finish,
      child: const Text('Done'),
    ),
    OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      onPressed: view_portfolio,
      child: const Text('View portfolio'),
    ),
  ];
}

/// Tombol sisi order: terisi hijau/merah saat dipilih, garis tipis saat tidak.
class _SideButton extends StatefulWidget {
  const _SideButton({
    super.key,
    required this.label,
    required this.tone,
    required this.text_tone,
    required this.on_tone,
    required this.selected,
    required this.on_tap,
  });

  final String label;
  final Color tone;
  final Color text_tone;
  final Color on_tone;
  final bool selected;
  final VoidCallback on_tap;

  @override
  State<_SideButton> createState() => _SideButtonState();
}

class _SideButtonState extends State<_SideButton> {
  var focused = false;
  var hovered = false;
  var pressed = false;

  Color fill() {
    if (!widget.selected) return hovered || pressed ? surface_violet : surface_violet.withValues(alpha: 0);
    if (pressed) return Color.alphaBlend(Colors.black.withValues(alpha: 0.16), widget.tone);
    if (hovered) return Color.alphaBlend(Colors.black.withValues(alpha: 0.08), widget.tone);
    return widget.tone;
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180);
    final corners = BorderRadius.circular(10);
    final selected = widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutQuart,
        height: 60,
        decoration: BoxDecoration(
          color: fill(),
          borderRadius: corners,
          border: Border.all(color: selected ? widget.tone : border),
        ),
        foregroundDecoration: focused ? BoxDecoration(borderRadius: corners, border: Border.all(color: ink, width: 2)) : null,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: corners,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.on_tap,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            onHover: (value) => setState(() => hovered = value),
            onHighlightChanged: (value) => setState(() => pressed = value),
            onFocusChange: (value) => setState(() => focused = value),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: duration,
                curve: Curves.easeOutQuart,
                style: TextStyle(
                  fontFamily: font_family,
                  fontSize: size_heading,
                  fontWeight: FontWeight.w500,
                  letterSpacing: tracking(size_heading),
                  color: selected ? widget.on_tone : widget.text_tone,
                ),
                child: Text(widget.label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol bulat -/+: satu ketukan satu langkah; ditahan, mengulang sampai dilepas.
class _HoldButton extends StatefulWidget {
  const _HoldButton({required this.tooltip, required this.icon, required this.on_step});

  final String tooltip;
  final String icon;
  final VoidCallback on_step;

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  Timer? timer;
  var pressed = false;
  var repeated = false;
  var focused = false;

  void start() {
    timer?.cancel();
    repeated = false;
    setState(() => pressed = true);
    timer = Timer(const Duration(milliseconds: 400), () {
      timer = Timer.periodic(const Duration(milliseconds: 70), (_) {
        repeated = true;
        widget.on_step();
      });
    });
  }

  void stop() {
    timer?.cancel();
    timer = null;
    if (mounted) setState(() => pressed = false);
  }

  void tap() {
    if (!repeated) widget.on_step();
    repeated = false;
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width < 520 ? 52.0 : 60.0;
    return Tooltip(
      message: widget.tooltip,
      child: AnimatedScale(
        scale: pressed ? 0.9 : 1,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 120),
        curve: Curves.easeOutQuart,
        child: Container(
          foregroundDecoration: focused ? BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink, width: 2)) : null,
          child: Material(
            color: surface_violet,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTapDown: (_) => start(),
              onTapUp: (_) => stop(),
              onTapCancel: stop,
              onTap: tap,
              hoverColor: border,
              highlightColor: border,
              onFocusChange: (value) => setState(() => focused = value),
              child: SizedBox(width: size, height: size, child: SolarIcon(widget.icon, size: 26, color: ink)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slider jumlah: lintasan tipis berwarna sisi order, gelembung nilai saat digeser, cincin fokus untuk keyboard.
class _SideSlider extends StatefulWidget {
  const _SideSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.tone,
    required this.label,
    required this.on_changed,
  });

  final double value;
  final double min;
  final double max;
  final int? divisions;
  final Color tone;
  final String label;
  final ValueChanged<double>? on_changed;

  @override
  State<_SideSlider> createState() => _SideSliderState();
}

class _SideSliderState extends State<_SideSlider> {
  var focused = false;

  @override
  Widget build(BuildContext context) {
    final calm = MediaQuery.disableAnimationsOf(context);
    final tone = widget.tone;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        trackShape: const RoundedRectSliderTrackShape(),
        activeTrackColor: tone,
        inactiveTrackColor: border,
        disabledActiveTrackColor: border,
        disabledInactiveTrackColor: border,
        thumbColor: tone,
        disabledThumbColor: muted.withValues(alpha: 0.5),
        thumbShape: _Thumb(ring: focused),
        overlayColor: tone.withValues(alpha: 0.14),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: calm ? ShowValueIndicator.never : ShowValueIndicator.onDrag,
        valueIndicatorShape: const RoundedRectSliderValueIndicatorShape(),
        valueIndicatorColor: tone,
        valueIndicatorTextStyle: display_style(size_body, weight: FontWeight.w500, color: background),
        mouseCursor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? SystemMouseCursors.basic : SystemMouseCursors.click,
        ),
      ),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) => setState(() => focused = value),
        child: Slider(
          value: widget.value,
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          label: widget.label,
          onChanged: widget.on_changed,
        ),
      ),
    );
  }
}

class _Thumb extends RoundSliderThumbShape {
  const _Thumb({required this.ring}) : super(enabledThumbRadius: 10, disabledThumbRadius: 8, elevation: 0, pressedElevation: 0);

  final bool ring;

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    super.paint(
      context,
      center,
      activationAnimation: activationAnimation,
      enableAnimation: enableAnimation,
      isDiscrete: isDiscrete,
      labelPainter: labelPainter,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      textDirection: textDirection,
      value: value,
      textScaleFactor: textScaleFactor,
      sizeWithOverflow: sizeWithOverflow,
    );
    if (!ring) return;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ink;
    context.canvas.drawCircle(center, enabledThumbRadius + 4, stroke);
  }
}

/// Argumen halaman `/trade`: saham, isian awal, dan pemuat ulang halaman di belakangnya.
class TradeArgs {
  const TradeArgs({this.ticker, this.draft, this.on_done});

  final String? ticker;
  final OrderDraft? draft;
  final VoidCallback? on_done;
}

/// Membuka alur beli/jual sebagai halaman, supaya bisa dibuka dari halaman mana pun.
Future<void> show_order_ticket(
  BuildContext context, {
  String? ticker,
  String side = 'buy',
  String type = 'market',
  double? price,
  int? qty,
  VoidCallback? on_done,
}) {
  final draft = OrderDraft(side: side, type: type, price: price, qty: qty);
  return Navigator.of(context).pushNamed<void>(
    '/trade',
    arguments: TradeArgs(ticker: ticker, draft: draft, on_done: on_done),
  );
}

/// Tombol X di atas judul tiket: redup, terang saat disorot, cincin fokus 2 px.
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.on_pressed});

  final VoidCallback on_pressed;

  @override
  Widget build(BuildContext context) {
    bool active(Set<WidgetState> states) =>
        states.contains(WidgetState.hovered) || states.contains(WidgetState.focused) || states.contains(WidgetState.pressed);
    return IconButton(
      tooltip: 'Close',
      onPressed: on_pressed,
      icon: const SolarIcon('close', size: 24),
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size(44, 44)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: const WidgetStatePropertyAll(CircleBorder()),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith((states) => active(states) ? ink : muted),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed) ? surface_violet : Colors.transparent,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? const BorderSide(color: ink, width: 2) : BorderSide.none,
        ),
      ),
    );
  }
}
