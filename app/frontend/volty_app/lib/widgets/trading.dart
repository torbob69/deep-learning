import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../data/api.dart';
import '../data/auth.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'order_ticket.dart';

/// Akun latihan dan order yang menunggu untuk satu halaman saham. Memuat ulang lewat REST setiap ada
/// sinyal di topik `account:{token}`; harga live ditangani widget yang menampilkannya.
class TradingController extends ChangeNotifier {
  TradingController(this.ticker) {
    Auth.instance.user.addListener(load);
    load();
  }

  final String ticker;
  Map<String, dynamic>? account;
  List<dynamic> orders = const [];
  StreamSubscription<dynamic>? _subscription;
  String? _watching;
  var _disposed = false;

  Map<String, dynamic>? get position {
    for (final row in (account?['positions'] as List?) ?? const []) {
      if (row['ticker'] == ticker) return row as Map<String, dynamic>;
    }
    return null;
  }

  int get held => (position?['qty'] as int?) ?? 0;

  List<dynamic> get open_orders =>
      [for (final order in orders) if (order['ticker'] == ticker && order['status'] == 'open') order];

  Future<void> load() async {
    try {
      final data = await Future.wait<dynamic>([Paper.account(), Paper.orders()]);
      if (_disposed) return;
      account = data[0] as Map<String, dynamic>;
      orders = data[1] as List;
      final token = account!['notify'] as String?;
      if (token != null && token != _watching) {
        _watching = token;
        _subscription?.cancel();
        _subscription = Api.events(['account:$token']).listen((_) => load());
      }
      notifyListeners();
    } catch (error) {
      // tanpa akun, Buy tetap membuka tiket (atau halaman masuk); Sell tetap nonaktif
      if (_disposed || !(error is ApiError && error.status == 401)) return;
      account = null;
      orders = const [];
      notifyListeners();
    }
  }

  Future<void> cancel(String id) async {
    try {
      await Paper.cancel(id);
    } catch (_) {}
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    Auth.instance.user.removeListener(load);
    _subscription?.cancel();
    super.dispose();
  }
}

/// Buy (utama) dan Sell (kedua). Sell nonaktif tanpa saham, dengan keterangan.
class TradeButtons extends StatelessWidget {
  const TradeButtons({super.key, required this.controller, required this.ticker, required this.on_buy, required this.on_sell});

  final TradingController controller;
  final String ticker;
  final VoidCallback on_buy;
  final VoidCallback on_sell;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final held = controller.held;
        return WDiv(className: 'flex flex-col gap-[6px]', children: [
          WDiv(className: 'flex flex-row items-center gap-3', children: [
            Expanded(child: FilledButton(style: buy_button_style(height: button_height), onPressed: on_buy, child: const Text('Buy'))),
            Expanded(
              child: Tooltip(
                message: held == 0 ? 'You hold no shares of $ticker' : 'Sell your shares',
                child: FilledButton(style: sell_button_style(height: button_height), onPressed: held == 0 ? null : on_sell, child: const Text('Sell')),
              ),
            ),
          ]),
          if (held == 0 && controller.account != null)
            WText('You hold no shares of $ticker, so there is nothing to sell.', className: 'text-meta text-muted'),
        ]);
      },
    );
  }
}

/// "Your position": jumlah, harga rata-rata, nilai live, dan untung rugi. Hanya tampil kalau ada saham.
class PositionCard extends StatelessWidget {
  const PositionCard({super.key, required this.controller, required this.ticker, this.on_sell, this.on_sell_all});

  final TradingController controller;
  final String ticker;
  final VoidCallback? on_sell;
  final VoidCallback? on_sell_all;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final position = controller.position;
        if (position == null) return const SizedBox.shrink();
        return LiveBuilder(builder: (context) {
          final qty = position['qty'] as num;
          final cost = (position['avg_cost'] as num).toDouble();
          final price = LivePrices.quotes.value[ticker]?.price ?? (position['price'] as num).toDouble();
          final pnl = (price - cost) * qty;
          final up = pnl >= 0;
          final tone = up ? gain_text : loss_text;
          final pnl_percent = cost == 0 ? 0.0 : (price / cost - 1).abs();
          Widget figure(String label, Widget value) =>
              WDiv(className: 'flex flex-col items-start', children: [
                WText(label, className: 'text-meta text-muted'),
                value,
              ]);
          return WDiv(className: 'flex flex-col items-start gap-3', children: [
            Semantics(header: true, child: const WText('Your position', className: 'text-heading font-medium text-ink')),
            WDiv(className: 'wrap gap-x-8 gap-y-3', children: [
              figure('Shares', Text('$qty', style: display_style(size_heading))),
              figure('Average cost', Text(usd(cost), style: display_style(size_heading))),
              figure('Market value', Text(usd(price * qty), style: display_style(size_heading))),
              figure(
                  'Unrealized profit / loss',
                  Text('${up ? '↑' : '↓'} ${up ? '+' : '−'}${usd(pnl.abs())} (${percent(pnl_percent, 2)})',
                      style: display_style(size_heading, color: tone))),
            ]),
            if (on_sell != null && on_sell_all != null)
              WDiv(className: 'wrap gap-x-3 gap-y-2', children: [
                FilledButton(style: sell_button_style(height: button_height), onPressed: on_sell, child: const Text('Sell')),
                FilledButton(style: sell_button_style(height: button_height), onPressed: on_sell_all, child: const Text('Sell all')),
              ]),
          ]);
        });
      },
    );
  }
}

/// Order limit/stop yang masih menunggu untuk saham ini, dengan Cancel.
class OpenOrders extends StatelessWidget {
  const OpenOrders({super.key, required this.controller});

  final TradingController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final open = controller.open_orders;
        if (open.isEmpty) return const SizedBox.shrink();
        return WDiv(className: 'flex flex-col', children: [
          Semantics(header: true, child: const WText('Open orders', className: 'text-heading font-medium text-ink')),
          WDiv(className: 'h-2'),
          for (final order in open)
            WDiv(className: 'flex flex-row items-center gap-2', children: [
              WDiv(className: 'flex-1', child: WText(order_summary(order), className: 'text-body text-ink')),
              TextButton(onPressed: () => controller.cancel(order['id'] as String), child: const Text('Cancel')),
            ]),
        ]);
      },
    );
  }
}
