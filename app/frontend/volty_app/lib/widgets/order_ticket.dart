import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'common.dart';
import 'glass.dart';
import 'logo.dart';

const paper_disclaimer = 'Practice account with virtual money, for education. These are not real trades and not investment advice. '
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
      final bar = order['fill_bar_ts'] == null ? '' : ' (5-minute bar from ${ny_clock(DateTime.parse(order['fill_bar_ts'] as String))} New York)';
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

enum _Step { form, review, done }

/// Tiket order seperti aplikasi broker: isi, tinjau, lalu konfirmasi. [ticker] tetap kalau diisi
/// (halaman saham), kalau tidak ada pemilih saham.
class OrderTicket extends StatefulWidget {
  const OrderTicket({super.key, this.ticker, this.draft, this.on_done, this.on_close});

  final String? ticker;
  final OrderDraft? draft;

  /// Dipanggil sesudah order terkirim, supaya halaman di belakangnya memuat ulang.
  final VoidCallback? on_done;

  /// Tombol "Done" di akhir; tanpa ini tiket kembali ke isian kosong.
  final VoidCallback? on_close;

  @override
  State<OrderTicket> createState() => _OrderTicketState();
}

class _OrderTicketState extends State<OrderTicket> {
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  late String? ticker = widget.ticker;
  late var side = widget.draft?.side ?? 'buy';
  late var type = widget.draft?.type ?? 'market';
  var step = _Step.form;
  var busy = false;
  String? message;
  var placed_ok = false;
  Object? error;
  Map<String, dynamic>? account;
  Object? account_error;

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
      step = _Step.form;
    }
    if (old.ticker != widget.ticker) ticker = widget.ticker;
  }

  @override
  void dispose() {
    qty.dispose();
    price.dispose();
    super.dispose();
  }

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
    if (draft?.side != 'sell' || draft?.qty != null || ticker == null || step != _Step.form) return;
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
    final value = int.tryParse(qty.text.trim());
    return value == null || value < 1 || value > 1000000 ? null : value;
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
        return 'Not enough cash: this order costs about ${usd(total)} and you have ${usd(cash)}.';
      }
    }
    return null;
  }

  void review() {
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

  bool get can_fill_max => account != null && (side == 'sell' || reference_price() != null);

  void fill_fraction(double fraction) {
    final most = max_shares();
    if (most == null) return;
    var count = (most * fraction).floor();
    if (fraction < 1 && count < 1 && most >= 1) count = 1;
    edit(() => qty.text = '$count');
  }

  Future<void> confirm() async {
    final amount = entered_price();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final order = await Paper.place({
        'ticker': ticker,
        'side': side,
        'type': type,
        'qty': shares(),
        if (type == 'limit') 'limit_price': amount,
        if (type == 'stop') 'stop_price': amount,
      });
      if (mounted) {
        setState(() {
          message = _placed_message(order);
          placed_ok = order['status'] != 'rejected';
          step = _Step.done;
        });
      }
      await load_account();
      widget.on_done?.call();
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    if (mounted) setState(() => busy = false);
  }

  void finish() {
    if (widget.on_close != null) {
      widget.on_close!();
      return;
    }
    setState(() {
      step = _Step.form;
      qty.text = '1';
      message = null;
    });
  }

  void view_portfolio() => Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);

  void edit(VoidCallback change) => setState(() {
        change();
        error = null;
      });

  Widget chip(String label, bool selected, VoidCallback? on_tap) {
    final active = on_tap != null;
    return Tappable(
      on_tap: on_tap ?? () {},
      selected: selected,
      corner: 16,
      child: WDiv(
        className: selected
            ? 'px-3.5 h-8 flex flex-row items-center justify-center rounded-[16px] border border-brand-strong bg-brand-soft'
            : 'px-3.5 h-8 flex flex-row items-center justify-center rounded-[16px] border border-line',
        child: WText(label,
            className: selected
                ? 'text-meta font-medium text-brand-strong'
                : active
                    ? 'text-meta text-ink'
                    : 'text-meta text-muted'),
      ),
    );
  }

  Widget type_choice(String label, String value) => chip(label, type == value, () => edit(() => type = value));

  Widget side_choice(String label, String value) {
    final selected = side == value;
    final buy = value == 'buy';
    return Expanded(
      child: Tappable(
        key: ValueKey('side-$value'),
        on_tap: () => edit(() => side = value),
        selected: selected,
        corner: 10,
        child: WDiv(
          className: selected
              ? (buy
                  ? 'w-full h-10 flex flex-row items-center justify-center rounded-[10px] border border-gain-text bg-gain'
                  : 'w-full h-10 flex flex-row items-center justify-center rounded-[10px] border border-loss-text bg-loss')
              : 'w-full h-10 flex flex-row items-center justify-center rounded-[10px] border border-transparent',
          child: WText(label,
              className: selected
                  ? 'text-body font-medium text-ink'
                  : buy
                      ? 'text-body font-normal text-gain-text'
                      : 'text-body font-normal text-loss-text'),
        ),
      ),
    );
  }

  Widget header() {
    final live = LivePrices.quotes.value[ticker];
    final last = last_price();
    final name = Api.directory[ticker]?['name'] as String? ?? ticker!;
    return WDiv(className: 'flex flex-row items-center gap-3', children: [
      StockLogo(ticker!, size: 40),
      WDiv(className: 'flex-1 flex flex-col items-start', children: [
        WText(name, className: 'text-body font-medium text-ink truncate'),
        WText(live == null ? ticker! : '$ticker · ${LivePrices.note_for(live)}', className: 'text-meta text-muted truncate'),
      ]),
      if (last != null) Text(usd(last), style: display_style(size_heading)),
    ]);
  }

  Widget label_above(String label, Widget child) => WDiv(className: 'flex flex-col items-stretch gap-1.5', children: [
        WText(label, className: 'text-meta text-muted'),
        child,
      ]);

  Widget row(String label, String value, {Color tone = ink}) =>
      WDiv(className: 'flex flex-row items-center gap-3 py-2.5', children: [
        WText(label, className: 'text-meta text-muted'),
        Expanded(child: Text(value, textAlign: TextAlign.right, style: display_style(size_body, weight: FontWeight.w400, color: tone))),
      ]);

  Widget summary(List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) children.add(const Divider(height: 1, thickness: 1, color: border));
      children.add(rows[i]);
    }
    return WDiv(className: 'flex flex-col items-stretch rounded-panel border border-line px-3', children: children);
  }

  @override
  Widget build(BuildContext context) {
    return LiveBuilder(builder: (context) {
      final market_open = account?['market_open'] == true;
      final closed = account != null && !market_open;
      final body = switch (step) {
        _Step.form => form_step(closed),
        _Step.review => review_step(),
        _Step.done => done_step(),
      };
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        if (widget.ticker == null && step == _Step.form)
          FutureBuilder<List<dynamic>>(
            future: Api.stocks(),
            builder: (context, snapshot) => TickerField(
                stocks: snapshot.data ?? const [], value: ticker, on_selected: (value) => edit(() => ticker = value)),
          ),
        if (ticker != null) header(),
        ...body,
        if (account_error != null) ErrorBox(account_error!, on_retry: load_account),
        const WText(paper_disclaimer, className: 'text-meta text-muted'),
      ]);
    });
  }

  List<Widget> form_step(bool closed) {
    final held = held_quantity();
    final total = estimate();
    final buying = side == 'buy';
    final limit_or_stop = type == 'limit' ? 'Limit' : 'Stop';
    final reference = reference_price();
    final fill_enabled = can_fill_max;
    return [
      WDiv(
          className: 'flex flex-row items-center gap-1 p-1 rounded-panel bg-raised border border-line',
          children: [side_choice('Buy', 'buy'), side_choice('Sell', 'sell')]),
      label_above(
          'Order type',
          WDiv(className: 'flex flex-col items-stretch gap-2', children: [
            WDiv(className: 'wrap gap-2', children: [
              type_choice('Market', 'market'),
              type_choice('Limit', 'limit'),
              type_choice('Stop', 'stop'),
            ]),
            WText(
                switch (type) {
                  'market' => 'Fills at the price of the latest 5-minute bar, only while the market is open.',
                  'limit' => buying
                      ? 'Waits until the price falls to your limit or lower.'
                      : 'Waits until the price rises to your limit or higher.',
                  _ => !buying
                      ? 'A stop-loss: waits until the price falls to your stop, then sells.'
                      : 'Waits until the price rises to your stop, then buys.',
                },
                className: 'text-meta text-muted'),
          ])),
      label_above(
          'Shares',
          WDiv(className: 'flex flex-col items-stretch gap-2', children: [
            WDiv(className: 'flex flex-row items-center gap-1 rounded-panel bg-raised border border-line px-1 py-1', children: [
              IconButton(tooltip: 'Fewer shares', icon: const Icon(Icons.remove), onPressed: () => step_shares(-1)),
              Expanded(
                child: TextField(
                    key: const ValueKey('shares'),
                    controller: qty,
                    textAlign: TextAlign.center,
                    style: display_style(size_title),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Min 1',
                      hintStyle: display_style(size_title, color: muted),
                      suffixText: 'shares',
                      suffixStyle: const TextStyle(color: muted, fontSize: size_meta),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (_) => edit(() {}),
                    onSubmitted: (_) => review()),
              ),
              IconButton(tooltip: 'More shares', icon: const Icon(Icons.add), onPressed: () => step_shares(1)),
            ]),
            WDiv(className: 'wrap gap-2', children: [
              chip('25%', false, fill_enabled ? () => fill_fraction(0.25) : null),
              chip('50%', false, fill_enabled ? () => fill_fraction(0.5) : null),
              chip('75%', false, fill_enabled ? () => fill_fraction(0.75) : null),
              chip('Max', false, fill_enabled ? () => fill_fraction(1) : null),
            ]),
          ])),
      if (type != 'market')
        label_above(
            '$limit_or_stop price (USD)',
            TextField(
                key: const ValueKey('price'),
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: '$limit_or_stop price per share',
                  prefixText: '\$ ',
                  prefixStyle: const TextStyle(color: muted),
                ),
                onChanged: (_) => edit(() {}),
                onSubmitted: (_) => review())),
      summary([
        row(type == 'market' ? 'Last price' : '$limit_or_stop price', reference == null ? '—' : usd(reference)),
        row(buying ? 'Estimated cost' : 'Estimated proceeds', total == null ? '—' : usd(total)),
        if (account != null)
          row(buying ? 'Available cash' : 'You hold', buying ? usd(cash) : '$held ${held == 1 ? 'share' : 'shares'}'),
      ]),
      if (error != null) ErrorBox(error!),
      FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: review,
          child: const Text('Review order')),
      if (closed)
        const WText('Market closed. Your order is queued and fills at the next open, 09:30 New York.',
            className: 'text-meta text-muted'),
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
      Semantics(header: true, child: const WText('Review your order', className: 'text-heading font-medium text-ink')),
      summary([
        row('Stock', ticker!),
        row('Action', buying ? 'Buy' : 'Sell', tone: buying ? gain_text : loss_text),
        row('Order type', what),
        row('Shares', '${shares()}'),
        row('Price', type == 'market' ? (last_price() == null ? 'Latest price' : usd(last_price()!)) : usd(trigger!)),
        if (type == 'market') row('Fills at', 'Latest 5-minute bar'),
        if (total != null) row(buying ? 'Estimated cost' : 'Estimated proceeds', usd(total)),
      ]),
      const WText('No fees and no slippage. This is virtual money, not a real trade.', className: 'text-meta text-muted'),
      if (error != null) ErrorBox(error!),
      FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: busy ? null : confirm,
          child: Text(busy ? 'Placing…' : 'Confirm')),
      OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: busy ? null : () => setState(() => step = _Step.form),
          child: const Text('Back')),
    ];
  }

  List<Widget> done_step() => [
        Semantics(
          liveRegion: true,
          child: WDiv(className: 'flex flex-col items-center gap-3 py-2', children: [
            WDiv(
              className: placed_ok
                  ? 'w-14 h-14 flex flex-row items-center justify-center rounded-[28px] border border-gain-text bg-gain'
                  : 'w-14 h-14 flex flex-row items-center justify-center rounded-[28px] border border-line bg-raised',
              child: Icon(placed_ok ? Icons.check : Icons.error_outline, color: placed_ok ? gain_text : muted, size: 28),
            ),
            WText(message ?? '', className: 'text-body font-medium text-ink text-center'),
          ]),
        ),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: finish,
            child: const Text('Done')),
        OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: view_portfolio,
            child: const Text('View portfolio')),
      ];
}

/// Tiket order dalam lembar bawah (HP) atau dialog (layar lebar), supaya bisa dibuka dari halaman mana pun.
Future<void> show_order_ticket(BuildContext context,
    {String? ticker, String side = 'buy', String type = 'market', double? price, int? qty, VoidCallback? on_done}) {
  final draft = OrderDraft(side: side, type: type, price: price, qty: qty);
  Widget content(BuildContext sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        WDiv(className: 'flex flex-row items-center', children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: WText(ticker == null ? 'New order' : 'Order $ticker', className: 'text-title font-medium text-ink'))),
          IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(sheet)),
        ]),
        Flexible(
            child: SingleChildScrollView(
                child: OrderTicket(ticker: ticker, draft: draft, on_done: on_done, on_close: () => Navigator.pop(sheet)))),
      ]);
  final barrier = Colors.black.withValues(alpha: 0.6);

  if (MediaQuery.sizeOf(context).width < 700) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: barrier,
      elevation: 0,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => GlassSurface(
        corners: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + MediaQuery.viewInsetsOf(sheet).bottom),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
              Center(child: WDiv(className: 'w-10 h-1 rounded-[2px] bg-line')),
              Flexible(child: content(sheet)),
            ]),
          ),
        ),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    barrierColor: barrier,
    builder: (dialog) => Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GlassSurface(child: WDiv(className: 'p-5', child: content(dialog))),
      ),
    ),
  );
}
