import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/format.dart';
import '../data/live.dart';
import '../data/paper.dart';
import '../theme.dart';
import 'order_ticket.dart';

/// Akun latihan dan order yang menunggu untuk satu halaman saham. Memuat ulang lewat REST setiap ada
/// sinyal di topik `account:{token}`; harga live ditangani widget yang menampilkannya.
class TradingController extends ChangeNotifier {
  TradingController(this.ticker) {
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
    } catch (_) {
      // tanpa akun, Buy tetap membuka tiket yang menampilkan errornya; Sell tetap nonaktif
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
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Row(spacing: 12, children: [
            Expanded(child: FilledButton(onPressed: on_buy, child: const Text('Buy'))),
            Expanded(
              child: Tooltip(
                message: held == 0 ? 'You hold no shares of $ticker' : 'Sell your shares',
                child: OutlinedButton(onPressed: held == 0 ? null : on_sell, child: const Text('Sell')),
              ),
            ),
          ]),
          if (held == 0 && controller.account != null)
            Text('You hold no shares of $ticker, so there is nothing to sell.', style: Theme.of(context).textTheme.bodySmall),
        ]);
      },
    );
  }
}

/// "Your position": jumlah, harga rata-rata, nilai live, dan untung rugi. Hanya tampil kalau ada saham.
class PositionCard extends StatelessWidget {
  const PositionCard({super.key, required this.controller, required this.ticker, required this.on_sell, required this.on_sell_all});

  final TradingController controller;
  final String ticker;
  final VoidCallback on_sell;
  final VoidCallback on_sell_all;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final position = controller.position;
        if (position == null) return const SizedBox.shrink();
        return LiveBuilder(builder: (context) {
          final text = Theme.of(context).textTheme;
          final qty = position['qty'] as num;
          final cost = (position['avg_cost'] as num).toDouble();
          final price = LivePrices.quotes.value[ticker]?.price ?? (position['price'] as num).toDouble();
          final pnl = (price - cost) * qty;
          final up = pnl >= 0;
          final tone = up ? gain_text : loss_text;
          final pnl_percent = cost == 0 ? 0.0 : (price / cost - 1).abs();
          Widget figure(String label, Widget value) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: text.bodySmall),
                value,
              ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Semantics(header: true, child: Text('Your position', style: text.titleLarge)),
            Wrap(spacing: 32, runSpacing: 12, children: [
              figure('Shares', Text('$qty', style: display_style(size_heading))),
              figure('Average cost', Text(usd(cost), style: display_style(size_heading))),
              figure('Market value', Text(usd(price * qty), style: display_style(size_heading))),
              figure(
                  'Unrealized profit / loss',
                  Text('${up ? '↑' : '↓'} ${up ? '+' : '−'}${usd(pnl.abs())} (${percent(pnl_percent, 2)})',
                      style: display_style(size_heading, color: tone))),
            ]),
            Wrap(spacing: 12, runSpacing: 8, children: [
              OutlinedButton(onPressed: on_sell, child: const Text('Sell')),
              OutlinedButton(onPressed: on_sell_all, child: const Text('Sell all')),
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
        final text = Theme.of(context).textTheme;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text('Open orders', style: text.titleLarge)),
          const SizedBox(height: 8),
          for (final order in open)
            Row(spacing: 8, children: [
              Expanded(child: Text(order_summary(order), style: text.bodyMedium)),
              TextButton(onPressed: () => controller.cancel(order['id'] as String), child: const Text('Cancel')),
            ]),
        ]);
      },
    );
  }
}
