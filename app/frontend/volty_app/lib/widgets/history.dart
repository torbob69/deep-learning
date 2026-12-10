import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../theme.dart';
import 'logo.dart';
import 'skeleton.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _week_days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _signed(num value) => '${value >= 0 ? '+' : '−'}${usd(value.abs())}';

String _arrow(num value) => value >= 0 ? '↑' : '↓';

String history_clock(DateTime utc) {
  final wib = utc.toUtc().add(const Duration(hours: 7));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${ny_clock(utc)}\u00a0NY\u00a0·\u00a0${two(wib.hour)}:${two(wib.minute)}\u00a0WIB';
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

/// Transaksi dan order yang tidak jadi, terbaru dulu, dikelompokkan per hari New York.
List<(String, List<HistoryEntry>)> history_groups(List<dynamic> trades, List<dynamic> orders, {int limit = 20}) {
  final entries = <HistoryEntry>[];
  for (final trade in trades) {
    entries.add(HistoryEntry(trade as Map<String, dynamic>, is_trade: true));
  }
  for (final order in orders) {
    final status = order['status'];
    if (status == 'cancelled' || status == 'rejected') entries.add(HistoryEntry(order as Map<String, dynamic>, is_trade: false));
  }
  entries.sort((a, b) => b.when.compareTo(a.when));
  final groups = <(String, List<HistoryEntry>)>[];
  for (final entry in entries.take(limit)) {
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
  return '${plural(count, 'trade')} this month · ${plural(buys, 'buy')}, ${plural(sells, 'sell')}';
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
  const TradeHistory({super.key, required this.trades, this.orders = const [], this.now});

  /// null selagi dimuat.
  final List<dynamic>? trades;
  final List<dynamic> orders;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final trades = this.trades;
    if (trades == null) return WDiv(className: 'pt-3', child: Skeleton.rows(4));
    final groups = history_groups(trades, orders);
    if (groups.isEmpty) {
      return WDiv(
        className: 'pt-2 flex flex-col items-start',
        child: WText('No trades yet. Your filled orders will appear here.', className: 'font-sans text-body text-muted'),
      );
    }
    final moment = (now ?? DateTime.now()).toUtc();
    final summary = history_summary(trades, moment);
    final realized = history_realized(trades, moment);
    final meta = Theme.of(context).textTheme.bodySmall!.copyWith(color: muted, fontFeatures: tabular);
    final children = <Widget>[
      if (summary != null)
        WDiv(
          className: 'pt-2',
          child: Text.rich(
            TextSpan(
              style: meta,
              children: [
                TextSpan(text: summary),
                if (realized != null) ...[
                  const TextSpan(text: ' · realized '),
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
    for (final (day, entries) in groups) {
      children.add(
        WDiv(
          className: 'pt-4 pb-1',
          child: Semantics(
            header: true,
            child: WText(history_day_label(day, moment), className: 'font-sans text-meta font-medium text-muted'),
          ),
        ),
      );
      for (final entry in entries) {
        children.add(entry.is_trade ? _trade_row(context, entry, meta) : _order_row(context, entry, meta));
      }
    }
    final animate = !MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0 : 1, end: 1),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: WDiv(className: 'flex flex-col items-stretch', children: children),
    );
  }

  Widget _tappable(BuildContext context, String ticker, Widget line) => bleed(
    Tappable(
      on_tap: () => Navigator.pushNamed(context, '/stocks/$ticker'),
      hover: primary_soft,
      child: WDiv(className: 'py-[6px] px-1', child: line),
    ),
  );

  Widget _trade_row(BuildContext context, HistoryEntry entry, TextStyle meta) {
    final trade = entry.item;
    final qty = trade['qty'] as num;
    final price = (trade['price'] as num).toDouble();
    final sold = trade['side'] == 'sell';
    final realized = trade['realized_pnl'] as num?;
    final name = Api.directory[entry.ticker]?['name'] as String? ?? '';
    final title = WDiv(
      className: 'flex items-baseline gap-1.5',
      children: [
        WText(entry.ticker, className: 'font-sans text-body font-medium text-ink'),
        Flexible(child: WText(name, className: 'font-sans text-meta text-muted truncate')),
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
          TextSpan(text: ' $qty\u00a0×\u00a0${usd(price)} · ${history_clock(entry.when)}'),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final figures = WDiv(
      className: 'flex flex-col items-end',
      children: [
        WText(
          usd(price * qty),
          className: 'font-sans text-body text-ink',
          textStyle: TextStyle(fontFeatures: tabular),
        ),
        if (sold && realized != null)
          Text('${_arrow(realized)} ${_signed(realized)}', style: meta.copyWith(color: realized >= 0 ? gain_text : loss_text)),
      ],
    );
    return _tappable(
      context,
      entry.ticker,
      WDiv(
        className: 'flex items-center gap-[10px]',
        children: [
          StockLogo(entry.ticker, size: 30),
          WDiv(className: 'flex-1 flex flex-col items-start', children: [title, detail]),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: figures),
          ),
        ],
      ),
    );
  }

  Widget _order_row(BuildContext context, HistoryEntry entry, TextStyle meta) {
    final order = entry.item;
    final what = '${order['side']} ${order['qty']} ${entry.ticker}';
    final reason = order['reason'] as String?;
    final text = order['status'] == 'rejected' ? 'Rejected: $what${reason == null ? '' : ', $reason'}' : 'Cancelled: $what';
    return _tappable(
      context,
      entry.ticker,
      WDiv(
        className: 'flex items-center gap-[10px]',
        children: [
          const SizedBox(width: 30),
          Expanded(
            child: Text('$text · ${history_clock(entry.when)}', style: meta, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
