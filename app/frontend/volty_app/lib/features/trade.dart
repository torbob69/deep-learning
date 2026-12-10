import 'package:material_ui/material_ui.dart';

import '../data/auth.dart';
import '../widgets/order_ticket.dart';
import '../widgets/sign_in.dart';

/// Alur beli/jual sebagai halaman penuh (`/trade`), bukan popup. Tanpa login tampil halaman masuk;
/// sesudah masuk, alur yang sama (saham dan isian awal) langsung lanjut.
class TradePage extends StatelessWidget {
  const TradePage({super.key, this.args});

  final TradeArgs? args;

  @override
  Widget build(BuildContext context) {
    final ticker = args?.ticker;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    void leave() => Navigator.of(context).maybePop();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: EdgeInsets.only(bottom: wide ? 40 : 0),
          child: ValueListenableBuilder<AuthUser?>(
            valueListenable: Auth.instance.user,
            builder: (context, user, _) {
              if (user == null) return const SignInPanel(title: 'Sign in to trade');
              return OrderTicket(
                ticker: ticker,
                draft: args?.draft,
                title: ticker == null ? 'New order' : 'Order $ticker',
                on_done: args?.on_done,
                on_close: leave,
                on_cancel: leave,
              );
            },
          ),
        ),
      ),
    );
  }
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
