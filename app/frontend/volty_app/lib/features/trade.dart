import 'package:material_ui/material_ui.dart';

import '../data/auth.dart';
import '../widgets/order_ticket.dart';
import '../widgets/sign_in.dart';
import '../widgets/trade_context.dart';

/// Alur beli/jual sebagai halaman penuh (`/trade`), bukan popup. Tanpa login tampil halaman masuk;
/// sesudah masuk, alur yang sama (saham dan isian awal) langsung lanjut. Di sebelah wizard (di HP: di bawahnya)
/// tampil data saham yang sedang diorder.
class TradePage extends StatelessWidget {
  const TradePage({super.key, this.args});

  final TradeArgs? args;

  static const two_columns = 860.0;

  @override
  Widget build(BuildContext context) {
    final ticker = args?.ticker;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    void leave() => Navigator.of(context).maybePop();
    void sell(int qty) => Navigator.of(context).pushReplacementNamed(
          '/trade',
          arguments: TradeArgs(ticker: ticker, draft: OrderDraft(side: 'sell', qty: qty), on_done: args?.on_done),
        );
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: Auth.instance.user,
      builder: (context, user, _) {
        if (user == null) return _centered(wide, const SignInPanel(title: 'Sign in to trade'));
        final ticket = OrderTicket(
          ticker: ticker,
          draft: args?.draft,
          title: ticker == null ? 'New order' : 'Order $ticker',
          on_done: args?.on_done,
          on_close: leave,
          on_cancel: leave,
        );
        if (ticker == null) return _centered(wide, ticket);
        return LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < two_columns) {
            return Padding(
              padding: EdgeInsets.only(bottom: wide ? 40 : 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ticket,
                    const SizedBox(height: 56),
                    TradeContext(key: ValueKey(ticker), ticker: ticker, on_sell: sell),
                  ]),
                ),
              ),
            );
          }
          // kolom kanan mulai sejajar judul, di bawah baris tombol Close (44 + 4)
          return Padding(
            padding: const EdgeInsets.only(bottom: 40),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Flexible(
                flex: 6,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ticket,
                    const SizedBox(height: 48),
                    TradePosition(key: ValueKey(ticker), ticker: ticker, on_sell: sell),
                  ]),
                ),
              ),
              const SizedBox(width: 56),
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: TradeContext(key: ValueKey(ticker), ticker: ticker, on_sell: sell, show_position: false),
                ),
              ),
            ]),
          );
        });
      },
    );
  }

  Widget _centered(bool wide, Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(padding: EdgeInsets.only(bottom: wide ? 40 : 0), child: child),
        ),
      );
}

/// Halaman `/sign-in` dari menu samping; kembali ke halaman sebelumnya sesudah masuk.
class SignInPage extends StatelessWidget {
  const SignInPage({super.key});

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SignInPanel(
          title: 'Sign in',
          on_signed_in: () => navigator.canPop() ? navigator.pop() : navigator.pushNamedAndRemoveUntil('/', (_) => false),
        ),
      ),
    );
  }
}
