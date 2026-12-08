import 'package:material_ui/material_ui.dart';

/// Dijeda lewat tombol di pita harga; berlaku untuk semua gerak yang berulang.
final motion_paused = ValueNotifier(false);

/// Masuk memudar sekali, untuk isi yang baru selesai dimuat.
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutQuart,
        child: child,
        builder: (context, value, child) => Opacity(opacity: value, child: child),
      );
}
