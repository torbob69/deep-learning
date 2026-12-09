import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'common.dart';

const paper_disclaimer = 'Practice account with virtual money, for education. These are not real trades and not investment advice. '
    'There is no slippage or fee, and prices come from IEX 5-minute bars.';

/// Isian awal tiket order, mis. dari saran stop-loss.
class OrderDraft {
  const OrderDraft({this.side = 'buy', this.type = 'market', this.price});

  final String side;
  final String type;
  final double? price;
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
      final trigger = order['type'] == 'limit' ? order['limit_price'] : order['stop_price'];
      return 'Waiting: ${order['side']} $what, ${order['type']} ${usd(trigger as num)}.';
  }
}

/// Tiket order. [ticker] tetap kalau diisi (halaman saham), kalau tidak ada pemilih saham.
class OrderTicket extends StatefulWidget {
  const OrderTicket({super.key, this.ticker, this.draft, this.on_done});

  final String? ticker;
  final OrderDraft? draft;
  final VoidCallback? on_done;

  @override
  State<OrderTicket> createState() => _OrderTicketState();
}

class _OrderTicketState extends State<OrderTicket> {
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  late String? ticker = widget.ticker;
  late var side = widget.draft?.side ?? 'buy';
  late var type = widget.draft?.type ?? 'market';
  var busy = false;
  String? message;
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

  /// Order jual dari saran stop-loss: jumlah awalnya seluruh posisi.
  void fill_quantity() {
    if (widget.draft?.side != 'sell' || ticker == null) return;
    final held = held_quantity();
    if (held > 0) qty.text = '$held';
  }

  int held_quantity() {
    for (final position in (account?['positions'] as List?) ?? const []) {
      if (position['ticker'] == ticker) return position['qty'] as int;
    }
    return 0;
  }

  Future<void> submit() async {
    final shares = int.tryParse(qty.text.trim());
    final amount = parse_amount(price.text);
    String? problem;
    if (ticker == null) {
      problem = 'Choose a stock first.';
    } else if (shares == null || shares < 1 || shares > 1000000) {
      problem = 'Shares must be a whole number from 1 to 1,000,000.';
    } else if (type != 'market' && (amount == null || amount >= 10000000)) {
      problem = 'Enter a ${type == 'limit' ? 'limit' : 'stop'} price between 0 and 10 million.';
    }
    if (problem != null) {
      setState(() {
        error = problem;
        message = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      message = null;
    });
    try {
      final order = await Paper.place({
        'ticker': ticker,
        'side': side,
        'type': type,
        'qty': shares,
        if (type == 'limit') 'limit_price': amount,
        if (type == 'stop') 'stop_price': amount,
      });
      if (mounted) setState(() => message = order_summary(order));
      await load_account();
      widget.on_done?.call();
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    if (mounted) setState(() => busy = false);
  }

  Widget choice(String label, String value, String current, void Function(String) pick) =>
      TextTab(label, selected: current == value, on_tap: () => setState(() => pick(value)));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final market_open = account?['market_open'] == true;
    final held = held_quantity();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      if (widget.ticker == null)
        FutureBuilder<List<dynamic>>(
          future: Api.stocks(),
          builder: (context, snapshot) => TickerField(
              stocks: snapshot.data ?? const [], value: ticker, on_selected: (value) => setState(() => ticker = value)),
        ),
      Wrap(spacing: 24, runSpacing: 4, children: [
        Wrap(children: [
          choice('Buy', 'buy', side, (v) => side = v),
          choice('Sell', 'sell', side, (v) => side = v),
        ]),
        Wrap(children: [
          choice('Market', 'market', type, (v) => type = v),
          choice('Limit', 'limit', type, (v) => type = v),
          choice('Stop', 'stop', type, (v) => type = v),
        ]),
      ]),
      Row(spacing: 12, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Field('Shares',
              child: TextField(
                  controller: qty, keyboardType: TextInputType.number, onSubmitted: (_) => busy ? null : submit())),
        ),
        if (type != 'market')
          Expanded(
            child: Field('${type == 'limit' ? 'Limit' : 'Stop'} price (USD)',
                child: TextField(
                    controller: price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onSubmitted: (_) => busy ? null : submit())),
          ),
      ]),
      Text(
          switch (type) {
            'market' => 'Fills at the price of the latest 5-minute bar, only while the market is open.',
            'limit' => side == 'buy'
                ? 'Waits until the price falls to your limit or lower.'
                : 'Waits until the price rises to your limit or higher.',
            _ => side == 'sell'
                ? 'A stop-loss: waits until the price falls to your stop, then sells.'
                : 'Waits until the price rises to your stop, then buys.',
          },
          style: text.bodySmall),
      if (account != null)
        Text(
            'Cash ${usd(account!['cash'] as num)}'
            '${ticker == null ? '' : ' · You hold $held ${ticker!}'}'
            '${market_open ? '' : ' · Market closed'}',
            style: text.bodySmall),
      FilledButton(
          onPressed: busy || (account != null && !market_open) ? null : submit,
          child: Text(busy ? 'Placing…' : '${side == 'buy' ? 'Buy' : 'Sell'} ${ticker ?? ''}'.trim())),
      if (account != null && !market_open)
        Text('Orders open 09:30 to 16:00 New York, Monday to Friday. Waiting orders keep checking while the market is open.',
            style: text.bodySmall),
      if (account_error != null) ErrorBox(account_error!, on_retry: load_account),
      if (error != null) ErrorBox(error!),
      if (message != null) Semantics(liveRegion: true, child: Text(message!, style: text.titleMedium)),
      Text(paper_disclaimer, style: text.bodySmall),
    ]);
  }
}

/// Tiket order dalam lembar bawah (HP) atau dialog (layar lebar), supaya bisa dibuka dari halaman mana pun.
Future<void> show_order_ticket(BuildContext context, {String? ticker, String side = 'buy', VoidCallback? on_done}) {
  final draft = OrderDraft(side: side);
  Widget content(BuildContext sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(ticker == null ? 'New order' : 'Order $ticker', style: Theme.of(sheet).textTheme.titleLarge))),
          IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(sheet)),
        ]),
        Flexible(child: SingleChildScrollView(child: OrderTicket(ticker: ticker, draft: draft, on_done: on_done))),
      ]);

  if (MediaQuery.sizeOf(context).width < 700) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(sheet).bottom),
        child: SafeArea(top: false, child: content(sheet)),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (dialog) => Dialog(
      backgroundColor: surface,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: Padding(padding: const EdgeInsets.all(20), child: content(dialog))),
    ),
  );
}
