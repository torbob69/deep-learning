import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'common.dart';
import 'logo.dart';
import 'market.dart';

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
class OrderTicket extends StatefulWidget {
  const OrderTicket({super.key, this.ticker, this.draft, this.on_done, this.on_close, this.title, this.on_cancel});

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

  @override
  State<OrderTicket> createState() => _OrderTicketState();
}

class _OrderTicketState extends State<OrderTicket> {
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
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
      step = initial_step();
      qty.text = '1';
      message = null;
    });
  }

  void view_portfolio() => Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);

  void edit(VoidCallback change) => setState(() {
    change();
    error = null;
  });

  bool get compact => MediaQuery.sizeOf(context).width < 520;

  bool get calm => MediaQuery.disableAnimationsOf(context);

  Color get side_tone => side == 'buy' ? gain_bright : loss_bright;

  Widget fill_link(String label, VoidCallback? on_tap) {
    final link = Tappable(
      on_tap: on_tap ?? () {},
      corner: 8,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: compact ? 10 : 16),
        child: WText(label, className: 'text-body font-medium text-muted'),
      ),
    );
    return on_tap == null ? Opacity(opacity: 0.5, child: link) : link;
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
          const Icon(Icons.chevron_right, size: 24, color: muted),
        ],
      ),
    ),
  );

  void go_back() => setState(() {
    error = null;
    step = step == _Step.review ? _Step.amount : _Step.kind;
  });

  Widget progress() {
    final index = step == _Step.kind ? 0 : (step == _Step.amount ? 1 : 2);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        index == 0
            ? const SizedBox(height: 40, width: 1)
            : Tappable(
                on_tap: go_back,
                corner: 8,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                  child: Row(
                    spacing: 2,
                    children: [
                      const Icon(Icons.chevron_left, size: 22, color: muted),
                      const WText('Back', className: 'text-body text-muted'),
                    ],
                  ),
                ),
              ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            for (var i = 0; i < 3; i++)
              AnimatedContainer(
                duration: calm ? Duration.zero : const Duration(milliseconds: 150),
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: i == index ? primary_strong : border),
              ),
          ],
        ),
      ],
    );
  }

  Widget side_button(String label, String value) => Expanded(
    child: _SideButton(
      key: ValueKey('side-$value'),
      label: label,
      tone: value == 'buy' ? gain_bright : loss_bright,
      selected: side == value,
      on_tap: () => edit(() => side = value),
    ),
  );

  Widget action_button(String label, VoidCallback? on_pressed) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: side_tone,
      foregroundColor: on_bright,
      disabledBackgroundColor: surface_violet,
      disabledForegroundColor: muted,
      minimumSize: const Size.fromHeight(56),
      textStyle: TextStyle(fontFamily: font_family, fontSize: size_heading, fontWeight: FontWeight.w500, letterSpacing: tracking(size_heading)),
    ),
    onPressed: on_pressed,
    child: Text(label),
  );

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
            WText(live == null ? ticker! : '$ticker · ${LivePrices.note_for(live)}', className: 'text-meta text-muted truncate'),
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

  Widget row(String label, String value, {Color tone = ink, double size = size_heading}) => WDiv(
    className: 'flex flex-row items-center gap-3 py-2.5',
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
        final gap = compact ? 20.0 : 22.0;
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
                      alignment: Alignment.centerRight,
                      child: working ? _CloseButton(on_pressed: widget.on_cancel!) : const SizedBox(height: 44),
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
            if (ticker != null && working)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [header(), progress()]),
            if (working)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 420 : 470),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: body),
              )
            else
              ...body,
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
    final base = compact ? 52.0 : 68.0;
    return Row(
      spacing: compact ? 12 : 20,
      children: [
        _HoldButton(tooltip: 'Fewer shares', icon: Icons.remove, on_step: () => step_shares(-1)),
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
        _HoldButton(tooltip: 'More shares', icon: Icons.add, on_step: () => step_shares(1)),
      ],
    );
  }

  List<Widget> amount_step(bool closed) {
    final held = held_quantity();
    final total = estimate();
    final buying = side == 'buy';
    final limit_or_stop = type == 'limit' ? 'Limit' : 'Stop';
    final fill_enabled = can_fill_max;
    final title = switch (type) {
      'market' => 'Market order',
      'limit' => 'Limit order',
      _ => 'Stop order',
    };
    return [
      step_title(title),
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
          onChanged: (_) => edit(() {}),
          onSubmitted: (_) => review(),
        ),
      WDiv(
        className: 'flex flex-col items-stretch gap-1',
        children: [
          share_count(),
          const Center(child: WText('shares', className: 'text-body text-muted')),
        ],
      ),
      WDiv(
        className: 'flex flex-row items-center justify-center gap-1',
        children: [
          fill_link('25%', fill_enabled ? () => fill_fraction(0.25) : null),
          fill_link('50%', fill_enabled ? () => fill_fraction(0.5) : null),
          fill_link('75%', fill_enabled ? () => fill_fraction(0.75) : null),
          fill_link('Max', fill_enabled ? () => fill_fraction(1) : null),
        ],
      ),
      WDiv(
        className: 'flex flex-col items-stretch',
        children: [
          WDiv(
            className: 'flex flex-row items-center gap-3 py-2.5',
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
          if (account != null) row(buying ? 'Available cash' : 'You hold', buying ? usd(cash) : '$held ${held == 1 ? 'share' : 'shares'}'),
        ],
      ),
      if (error != null) ErrorBox(error!),
      action_button('Next', review),
      if (closed) const WText('Market closed: fills at the next open, 09:30 New York.', className: 'text-body text-muted text-center'),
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
            child: Icon(placed_ok ? Icons.check : Icons.error_outline, color: placed_ok ? gain_text : muted, size: 34),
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
  const _SideButton({super.key, required this.label, required this.tone, required this.selected, required this.on_tap});

  final String label;
  final Color tone;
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
                  color: selected ? on_bright : widget.tone,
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
  final IconData icon;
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
              child: SizedBox(width: size, height: size, child: Icon(widget.icon, size: 26, color: ink)),
            ),
          ),
        ),
      ),
    );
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
      icon: const Icon(Icons.close, size: 24),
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
