import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'glass.dart';
import 'history.dart' show bleed;
import 'logo.dart';
import 'pager.dart';
import 'waiting_bird.dart';

const waiting_row_height_wide = 60.0;
const waiting_row_height_narrow = 152.0;
const _stock_width = 156.0;
const _compact_stock_width = 124.0;
const waiting_wide_width = 940.0;
const waiting_compact_width = 540.0;
const _compact_type_width = 112.0;
const _compact_qty_width = 32.0;
const _compact_trigger_width = 92.0;
const _compact_cancel_width = 44.0;
const _compact_gap = 8.0;
const _compact_bar_width = 64.0;
const waiting_collapse_duration = Duration(milliseconds: 260);
const proximity_empty_percent = 8.0;

const _x_icon = IconData(0xe4f6, fontFamily: 'Phosphor');
const _moon_icon = IconData(0xe330, fontFamily: 'Phosphor');

const _type_width = 172.0;
const _qty_width = 52.0;
const _trigger_width = 104.0;
const _value_width = 112.0;
const _cancel_width = 96.0;
const _column_gap = 12.0;
const _bar_width = 72.0;
const _bar_height = 4.0;
const _tick_height = 10.0;
const _logo_size = 32.0;
const _logo_gap = 10.0;
const _week_days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

double? order_trigger(Map<String, dynamic> order) {
  if (order['type'] == 'market') return null;
  final price = order[order['type'] == 'limit' ? 'limit_price' : 'stop_price'] as num?;
  return price?.toDouble();
}

/// How far the current price still has to move, in percent of the current price, until the order can trigger.
/// Buy limits and sell stops wait for the price to fall; sell limits and buy stops wait for it to rise. 0 once it
/// has reached the trigger. Null for market orders and when there is no price.
double? distance_percent(Map<String, dynamic> order, double? price) {
  final trigger = order_trigger(order);
  if (trigger == null || price == null || price <= 0) return null;
  final waits_for_fall = (order['type'] == 'limit') == (order['side'] == 'buy');
  final away = waits_for_fall ? (price - trigger) / price : (trigger - price) / price;
  return away <= 0 ? 0 : away * 100;
}

/// Full at 0% away, empty at 8% or more.
double proximity_fill(double away_percent) => (1 - away_percent / proximity_empty_percent).clamp(0.0, 1.0);

/// Quantity times the trigger price, or times the current price for a market order. Null when neither is known.
double? estimated_value(Map<String, dynamic> order, double? price) {
  final unit = order_trigger(order) ?? (order['type'] == 'market' ? price : null);
  if (unit == null) return null;
  return (order['qty'] as num) * unit;
}

String placed_label(DateTime created, DateTime now) {
  final day = ny_day(created);
  final today = ny_day(now);
  final clock = ny_clock(created);
  final days_ago = DateTime.parse(today).difference(DateTime.parse(day)).inDays;
  if (days_ago <= 0) return 'Today $clock';
  if (days_ago == 1) return 'Yesterday $clock';
  if (days_ago < 7) return '${_week_days[DateTime.parse(day).weekday - 1]} $clock';
  return '${short_date(day)} $clock';
}

String _type_label(Map<String, dynamic> order) => switch (order['type']) {
      'limit' => 'Limit',
      'stop' => 'Stop',
      _ => 'Market',
    };

/// The waiting-orders table of the Portfolio panel: the Positions grid on wide panels, a stacked row on narrow ones.
/// Rows are fixed height and the list keeps the height of five rows, so the pager stays put.
class WaitingOrders extends StatefulWidget {
  const WaitingOrders({
    super.key,
    required this.orders,
    required this.page,
    required this.on_page,
    required this.price_of,
    required this.market_open,
    required this.on_cancel,
    required this.on_changed,
    this.now,
    this.body_size = size_body,
    this.meta_size = size_meta,
  });

  final List<dynamic> orders;
  final int page;
  final ValueChanged<int> on_page;
  final double? Function(String ticker) price_of;
  final bool market_open;
  final Future<void> Function(String id) on_cancel;
  final VoidCallback on_changed;
  final DateTime? now;
  final double body_size;
  final double meta_size;

  @override
  State<WaitingOrders> createState() => _WaitingOrdersState();
}

class _WaitingOrdersState extends State<WaitingOrders> {
  final removing = <String>{};
  final timers = <Timer>[];

  @override
  void dispose() {
    for (final timer in timers) {
      timer.cancel();
    }
    super.dispose();
  }

  Future<void> cancel(Map<String, dynamic> order) async {
    final id = order['id'] as String;
    if (removing.contains(id)) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await widget.on_cancel(id);
    } catch (_) {
      widget.on_changed();
      return;
    }
    if (!mounted) {
      widget.on_changed();
      return;
    }
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : waiting_collapse_duration;
    setState(() => removing.add(id));
    show_toast(messenger, 'Order cancelled');
    timers.add(Timer(duration, widget.on_changed));
  }

  TextStyle style(double size, {FontWeight weight = FontWeight.w400, Color color = ink}) =>
      display_style(size, weight: weight, color: color, height: 1.4);

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now().toUtc();
    final page = clamp_page(widget.orders.length, widget.page);
    return LayoutBuilder(builder: (context, constraints) {
      final narrow = constraints.maxWidth < waiting_compact_width;
      final compact = !narrow && constraints.maxWidth < waiting_wide_width;
      final row_height = narrow ? waiting_row_height_narrow : waiting_row_height_wide;
      if (widget.orders.isEmpty) {
        return ReservedRows(height: page_size_default * row_height, child: _empty());
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!narrow) _header(compact: compact),
        ReservedRows(
          height: page_size_default * row_height,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final order in page_items(widget.orders, page))
              _CollapsingRow(
                key: ValueKey(order['id']),
                collapsed: removing.contains(order['id']),
                child: narrow ? _narrow_row(context, order as Map<String, dynamic>, now) : _wide_row(context, order as Map<String, dynamic>, now, compact: compact),
              ),
          ]),
        ),
        Pager(total: widget.orders.length, page: page, label_size: widget.meta_size, on_page: widget.on_page),
      ]);
    });
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
        const WaitingBird(),
        const SizedBox(height: 8),
        Text('No waiting orders', style: style(size_heading, weight: FontWeight.w500)),
        Text('Orders waiting for a price show here.', textAlign: TextAlign.center, style: style(widget.body_size, color: muted)),
      ]),
    );
  }

  Widget _line(Widget stock, List<(double, Widget)> cells, {double gap = _column_gap, double stock_width = _stock_width}) {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      SizedBox(width: stock_width, child: stock),
      for (final (width, cell) in cells) ...[
        SizedBox(width: gap),
        if (width < 0) Expanded(child: cell) else SizedBox(width: width, child: cell),
      ],
    ]);
  }

  Widget _header({bool compact = false}) {
    final heading = style(widget.meta_size, weight: FontWeight.w500, color: muted);
    Widget label(String text, {bool right = false}) => Text(text, style: heading, textAlign: right ? TextAlign.right : TextAlign.left);
    final distance_label = Padding(padding: EdgeInsets.only(left: compact ? 0 : 18), child: label('Distance'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: compact
          ? _line(label('Stock'), [
              (_compact_type_width, label('Type')),
              (_compact_qty_width, label('Qty', right: true)),
              (_compact_trigger_width, label('Trigger', right: true)),
              (-1, distance_label),
              (_compact_cancel_width, const SizedBox.shrink()),
            ], gap: _compact_gap, stock_width: _compact_stock_width)
          : _line(label('Stock'), [
              (_type_width, label('Type')),
              (_qty_width, label('Qty', right: true)),
              (_trigger_width, label('Trigger', right: true)),
              (-1, distance_label),
              (_value_width, label('Est. value', right: true)),
              (_cancel_width, const SizedBox.shrink()),
            ]),
    );
  }

  Widget _tag(Map<String, dynamic> order) {
    final buy = order['side'] == 'buy';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: buy ? gain : loss, borderRadius: BorderRadius.circular(6)),
      child: Text(
        buy ? 'Buy' : 'Sell',
        style: display_style(12, weight: FontWeight.w500, color: buy ? on_gain : on_loss, height: 1),
      ),
    );
  }

  Widget _stock(String ticker) {
    final name = Text(
      Api.directory[ticker]?['name'] as String? ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style(widget.meta_size, color: muted),
    );
    return Row(children: [
      StockLogo(ticker, size: _logo_size),
      const SizedBox(width: _logo_gap),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(ticker, maxLines: 1, overflow: TextOverflow.ellipsis, style: style(widget.body_size, weight: FontWeight.w500)),
          name,
        ]),
      ),
    ]);
  }

  Widget _bar(double away) {
    final fill = proximity_fill(away);
    return ExcludeSemantics(
      child: SizedBox(
        height: _tick_height,
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          const top = (_tick_height - _bar_height) / 2;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: top, height: _bar_height, child: const DecoratedBox(decoration: BoxDecoration(color: border, borderRadius: BorderRadius.all(Radius.circular(2))))),
            Positioned(
              left: 0,
              top: top,
              height: _bar_height,
              width: width * fill,
              child: const DecoratedBox(decoration: BoxDecoration(color: primary_strong, borderRadius: BorderRadius.all(Radius.circular(2)))),
            ),
            const Positioned(right: -1, top: 0, height: _tick_height, width: 2, child: DecoratedBox(decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.all(Radius.circular(1))))),
          ]);
        }),
      ),
    );
  }

  Widget _queued_note({required bool one_line}) {
    final text = widget.market_open ? 'Fills at the next price' : 'Fills at the next open';
    final label = Text(text, maxLines: one_line ? 1 : 2, overflow: TextOverflow.ellipsis, style: style(widget.meta_size, color: primary_strong));
    final moon = widget.market_open ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(right: 6), child: Icon(_moon_icon, size: 16, color: primary_strong));
    if (one_line) {
      return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [moon, label]));
    }
    return Row(children: [moon, Expanded(child: label)]);
  }

  Widget _distance(Map<String, dynamic> order, double? price, {required double bar_width, bool one_line = false}) {
    if (order['type'] == 'market') return _queued_note(one_line: one_line);
    final away = distance_percent(order, price);
    if (away == null) return Text('–', style: style(widget.meta_size, color: muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('${away.toStringAsFixed(1)}% away', style: style(widget.meta_size)),
      const SizedBox(height: 2),
      SizedBox(width: bar_width, child: _bar(away)),
    ]);
  }

  Widget _cancel(Map<String, dynamic> order, {bool icon_only = false}) {
    final label = 'Cancel ${order['side']} ${order['ticker']} order';
    return Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: () => cancel(order),
      child: Tappable(
        on_tap: () => cancel(order),
        hover: loss_text.withValues(alpha: 0.1),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: icon_only ? 6 : 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_x_icon, size: 16, color: muted),
                if (!icon_only) ...[
                  const SizedBox(width: 6),
                  Text('Cancel', style: style(widget.meta_size, weight: FontWeight.w500, color: muted)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row_shell(BuildContext context, Map<String, dynamic> order, double height, Widget line) {
    final ticker = order['ticker'] as String;
    return bleed(
      Tappable(
        on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
        hover: primary_soft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(height: height, child: Center(child: line)),
        ),
      ),
      12,
    );
  }

  Widget _wide_row(BuildContext context, Map<String, dynamic> order, DateTime now, {bool compact = false}) {
    final ticker = order['ticker'] as String;
    final price = widget.price_of(ticker);
    final trigger = order_trigger(order);
    final value = estimated_value(order, price);
    final created = DateTime.parse(order['created_at'] as String).toUtc();
    Widget figure(String text) => Text(text, textAlign: TextAlign.right, style: style(widget.body_size, weight: FontWeight.w500));
    final type = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _tag(order),
        const SizedBox(width: 8),
        Flexible(child: Text(_type_label(order), maxLines: 1, overflow: TextOverflow.ellipsis, style: style(widget.body_size))),
      ]),
      Text('Placed ${placed_label(created, now)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: style(widget.meta_size, color: muted)),
    ]);
    final trigger_text = trigger == null ? '–' : usd(trigger);
    final Widget line;
    if (compact) {
      final trigger_cell = Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: figure(trigger_text)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text('Est. ${value == null ? '–' : usd(value)}', style: style(widget.meta_size, color: muted)),
        ),
      ]);
      line = _line(_stock(ticker), [
        (_compact_type_width, type),
        (_compact_qty_width, figure('${order['qty']}')),
        (_compact_trigger_width, trigger_cell),
        (-1, _distance(order, price, bar_width: _compact_bar_width)),
        (_compact_cancel_width, Align(alignment: Alignment.centerRight, child: _cancel(order, icon_only: true))),
      ], gap: _compact_gap, stock_width: _compact_stock_width);
    } else {
      line = _line(_stock(ticker), [
        (_type_width, type),
        (_qty_width, figure('${order['qty']}')),
        (_trigger_width, figure(trigger_text)),
        (-1, Padding(padding: const EdgeInsets.only(left: 18), child: _distance(order, price, bar_width: _bar_width))),
        (_value_width, figure(value == null ? '–' : usd(value))),
        (_cancel_width, Align(alignment: Alignment.centerRight, child: _cancel(order))),
      ]);
    }
    return _row_shell(context, order, waiting_row_height_wide, line);
  }

  Widget _narrow_row(BuildContext context, Map<String, dynamic> order, DateTime now) {
    final ticker = order['ticker'] as String;
    final price = widget.price_of(ticker);
    final trigger = order_trigger(order);
    final value = estimated_value(order, price);
    final created = DateTime.parse(order['created_at'] as String).toUtc();
    const indent = _logo_size + _logo_gap;
    final top = Row(children: [
      Expanded(child: _stock(ticker)),
      const SizedBox(width: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 128),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Text(value == null ? '–' : usd(value), style: style(widget.body_size, weight: FontWeight.w500)),
            Text('Est. value', style: style(widget.meta_size, color: muted)),
          ]),
        ),
      ),
    ]);
    final summary = Row(children: [
      _tag(order),
      const SizedBox(width: 8),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '${_type_label(order)}, ${order['qty']} ${order['qty'] == 1 ? 'share' : 'shares'}${trigger == null ? '' : ' at ${usd(trigger)}'}',
            style: style(widget.body_size),
          ),
        ),
      ),
    ]);
    final footer = Row(children: [
      Expanded(
        child: Text('Placed ${placed_label(created, now)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: style(widget.meta_size, color: muted)),
      ),
      _cancel(order),
    ]);
    final line = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      top,
      const SizedBox(height: 6),
      Padding(padding: const EdgeInsets.only(left: indent), child: summary),
      const SizedBox(height: 6),
      Padding(padding: const EdgeInsets.only(left: indent), child: _distance(order, price, bar_width: double.infinity, one_line: true)),
      Padding(padding: const EdgeInsets.only(left: indent), child: footer),
    ]);
    return _row_shell(context, order, waiting_row_height_narrow, line);
  }
}

class _CollapsingRow extends StatelessWidget {
  const _CollapsingRow({super.key, required this.collapsed, required this.child});

  final bool collapsed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: collapsed ? 0 : 1),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : waiting_collapse_duration,
      curve: Curves.easeOut,
      builder: (context, value, child) => ClipRect(
        child: Align(alignment: Alignment.topCenter, heightFactor: value, child: Opacity(opacity: value, child: child)),
      ),
      child: child,
    );
  }
}
