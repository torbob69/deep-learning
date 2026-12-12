import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'logo.dart';
import 'pager.dart';
import 'skeleton.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _week_days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _signed(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

String _arrow(num value) => value >= 0 ? '↑' : '↓';

String history_clock(DateTime utc) {
  final wib = utc.toUtc().add(const Duration(hours: 7));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${ny_clock(utc)}\u00a0NY,\u00a0${two(wib.hour)}:${two(wib.minute)}\u00a0WIB';
}

/// "Today", "Yesterday", lalu "Tue, 8 Dec" (tahun hanya kalau bukan tahun ini); semuanya hari New York.
String history_day_label(String day, DateTime now) {
  final today = ny_day(now);
  final today_date = DateTime.parse(today);
  final yesterday = today_date.subtract(const Duration(days: 1));
  final date = DateTime.parse(day);
  if (day == today) return 'Today';
  if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) return 'Yesterday';
  final label = '${_week_days[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';
  return date.year == today_date.year ? label : '$label ${date.year}';
}

const row_inset = 4.0;
const history_heading_height = 40.0;
const history_row_height_wide = 62.0;
const history_row_height_narrow = 80.0;
const history_wide_width = 560.0;

/// Latar hover baris melebar ke samping sebesar padding barisnya, jadi isi baris sejajar dengan judul kolom dan tab.
Widget bleed(Widget child, [double amount = row_inset]) => LayoutBuilder(
  builder: (context, constraints) {
    final width = constraints.maxWidth + amount * 2;
    return OverflowBox(minWidth: width, maxWidth: width, fit: OverflowBoxFit.deferToChild, child: child);
  },
);

/// Satu baris riwayat: transaksi terisi, atau order yang dibatalkan/ditolak.
class HistoryEntry {
  HistoryEntry(this.item, {required this.is_trade})
    : when = DateTime.parse((is_trade ? item['executed_at'] : item['created_at']) as String).toUtc();

  final Map<String, dynamic> item;
  final bool is_trade;
  final DateTime when;

  String get ticker => item['ticker'] as String;
}

List<HistoryEntry> history_entries(List<dynamic> trades, List<dynamic> orders) {
  final entries = <HistoryEntry>[];
  for (final trade in trades) {
    entries.add(HistoryEntry(trade as Map<String, dynamic>, is_trade: true));
  }
  for (final order in orders) {
    final status = order['status'];
    if (status == 'cancelled' || status == 'rejected') entries.add(HistoryEntry(order as Map<String, dynamic>, is_trade: false));
  }
  entries.sort((a, b) => b.when.compareTo(a.when));
  return entries;
}

/// Transaksi dan order yang tidak jadi, terbaru dulu, dikelompokkan per hari New York; hanya satu halaman (page, dari 0).
List<(String, List<HistoryEntry>)> history_groups(List<dynamic> trades, List<dynamic> orders, {int page = 0, int page_size = page_size_default}) {
  final groups = <(String, List<HistoryEntry>)>[];
  for (final entry in page_items(history_entries(trades, orders), page, page_size)) {
    final day = ny_day(entry.when);
    if (groups.isEmpty || groups.last.$1 != day) groups.add((day, <HistoryEntry>[]));
    groups.last.$2.add(entry);
  }
  return groups;
}

/// Ringkasan bulan berjalan (New York), atau null kalau bulan ini belum ada transaksi.
String? history_summary(List<dynamic> trades, DateTime now) {
  final month = ny_day(now).substring(0, 7);
  var buys = 0;
  var sells = 0;
  for (final trade in trades) {
    if (ny_day(DateTime.parse(trade['executed_at'] as String)).substring(0, 7) != month) continue;
    if (trade['side'] == 'buy') {
      buys++;
    } else {
      sells++;
    }
  }
  final count = buys + sells;
  if (count == 0) return null;
  String plural(int value, String word) => '$value $word${value == 1 ? '' : 's'}';
  return '${plural(count, 'trade')} this month: ${plural(buys, 'buy')}, ${plural(sells, 'sell')}';
}

/// Laba/rugi yang sudah terealisasi bulan ini, atau null kalau bulan ini belum ada penjualan.
double? history_realized(List<dynamic> trades, DateTime now) {
  final month = ny_day(now).substring(0, 7);
  double? total;
  for (final trade in trades) {
    final realized = trade['realized_pnl'] as num?;
    if (realized == null) continue;
    if (ny_day(DateTime.parse(trade['executed_at'] as String)).substring(0, 7) != month) continue;
    total = (total ?? 0) + realized;
  }
  return total;
}

/// Riwayat transaksi di Home: tanpa kotak dan garis, hanya judul hari dan jarak.
class TradeHistory extends StatelessWidget {
  const TradeHistory({
    super.key,
    required this.trades,
    this.orders = const [],
    this.now,
    this.page = 0,
    this.on_page,
    this.body_size = size_body,
    this.meta_size = size_meta,
  });

  /// null selagi dimuat.
  final List<dynamic>? trades;
  final List<dynamic> orders;
  final DateTime? now;
  final int page;
  final ValueChanged<int>? on_page;
  final double body_size;
  final double meta_size;

  TextStyle _body(FontWeight weight, [Color color = ink]) => display_style(body_size, weight: weight, color: color, height: 1.4);

  @override
  Widget build(BuildContext context) {
    final trades = this.trades;
    if (trades == null) return WDiv(className: 'pt-3', child: Skeleton.rows(4));
    return LayoutBuilder(builder: (context, constraints) => _content(context, trades, constraints.maxWidth >= history_wide_width));
  }

  /// Height of the tallest page, and never less than five entries under one heading, so the pager does not move between pages.
  double _reserved_height(List<dynamic> trades, double row_height) {
    final total = history_entries(trades, orders).length;
    var reserved = page_size_default * row_height + history_heading_height;
    for (var index = 0; index < page_count(total); index++) {
      final groups = history_groups(trades, orders, page: index);
      var height = groups.length * history_heading_height;
      for (final (_, entries) in groups) {
        height += entries.length * row_height;
      }
      if (height > reserved) reserved = height;
    }
    return reserved;
  }

  Widget _content(BuildContext context, List<dynamic> trades, bool wide) {
    final row_height = wide ? history_row_height_wide : history_row_height_narrow;
    final reserved = _reserved_height(trades, row_height);
    final total = history_entries(trades, orders).length;
    final groups = history_groups(trades, orders, page: page);
    if (groups.isEmpty) {
      return ReservedRows(
        height: reserved,
        child: WDiv(
          className: 'pt-2 flex flex-col items-start',
          child: Text('No trades yet. Your filled orders will appear here.', style: _body(FontWeight.w400, muted)),
        ),
      );
    }
    final moment = (now ?? DateTime.now()).toUtc();
    final summary = history_summary(trades, moment);
    final realized = history_realized(trades, moment);
    final meta = display_style(meta_size, weight: FontWeight.w400, color: muted, height: 1.45);
    final summary_line = <Widget>[
      if (summary != null)
        WDiv(
          className: 'pt-2',
          child: Text.rich(
            TextSpan(
              style: meta,
              children: [
                TextSpan(text: summary),
                if (realized != null) ...[
                  const TextSpan(text: ', realized '),
                  TextSpan(
                    text: '${_arrow(realized)} ${_signed(realized)}',
                    style: meta.copyWith(color: realized >= 0 ? gain_text : loss_text),
                  ),
                ],
              ],
            ),
          ),
        ),
    ];
    final children = <Widget>[];
    for (final (day, entries) in groups) {
      children.add(
        SizedBox(
          height: history_heading_height,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Semantics(
                header: true,
                child: Text(history_day_label(day, moment), style: meta.copyWith(fontWeight: FontWeight.w500)),
              ),
            ),
          ),
        ),
      );
      for (final entry in entries) {
        children.add(entry.is_trade ? _trade_row(context, entry, meta, wide) : _order_row(context, entry, meta, wide));
      }
    }
    final animate = !MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0 : 1, end: 1),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: WDiv(className: 'flex flex-col items-stretch', children: [
        ...summary_line,
        ReservedRows(height: reserved, child: WDiv(className: 'flex flex-col items-stretch', children: children)),
        if (on_page != null) Pager(total: total, page: page, label_size: meta_size, on_page: on_page!),
      ]),
    );
  }

  Widget _tappable(BuildContext context, String ticker, {required bool wide, required Widget line}) => bleed(
    Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: WDiv(
        className: 'px-1',
        child: SizedBox(height: wide ? history_row_height_wide : history_row_height_narrow, child: Center(child: line)),
      ),
    ),
  );

  Widget _trade_row(BuildContext context, HistoryEntry entry, TextStyle meta, bool wide) {
    final trade = entry.item;
    final qty = trade['qty'] as num;
    final price = (trade['price'] as num).toDouble();
    final sold = trade['side'] == 'sell';
    final realized = trade['realized_pnl'] as num?;
    final name = Api.directory[entry.ticker]?['name'] as String? ?? '';
    final title = WDiv(
      className: 'flex items-baseline gap-1.5',
      children: [
        Text(entry.ticker, style: _body(FontWeight.w500)),
        Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta)),
      ],
    );
    final detail = Text.rich(
      TextSpan(
        style: meta,
        children: [
          TextSpan(
            text: sold ? 'Sold' : 'Bought',
            style: meta.copyWith(color: ink),
          ),
          TextSpan(text: ' $qty\u00a0×\u00a0${usd(price)} at ${history_clock(entry.when)}'),
        ],
      ),
      maxLines: wide ? 1 : 2,
      overflow: TextOverflow.ellipsis,
    );
    final figures = WDiv(
      className: 'flex flex-col items-end',
      children: [
        Text(usd(price * qty), style: _body(FontWeight.w400)),
        if (sold && realized != null)
          Text('${_arrow(realized)} ${_signed(realized)}', style: meta.copyWith(color: realized >= 0 ? gain_text : loss_text)),
      ],
    );
    return _tappable(
      context,
      entry.ticker,
      wide: wide,
      line: WDiv(
        className: 'flex items-center gap-[10px]',
        children: [
          StockLogo(entry.ticker, size: 32),
          WDiv(className: 'flex-1 flex flex-col items-start', children: [title, detail]),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: figures),
          ),
        ],
      ),
    );
  }

  Widget _order_row(BuildContext context, HistoryEntry entry, TextStyle meta, bool wide) {
    final order = entry.item;
    final what = '${order['side']} ${order['qty']} ${entry.ticker}';
    final reason = order['reason'] as String?;
    final text = order['status'] == 'rejected' ? 'Rejected: $what${reason == null ? '' : ', $reason'}' : 'Cancelled: $what';
    return _tappable(
      context,
      entry.ticker,
      wide: wide,
      line: WDiv(
        className: 'flex items-center gap-[10px]',
        children: [
          const SizedBox(width: 32),
          Expanded(
            child: Text('$text at ${history_clock(entry.when)}', style: meta, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
