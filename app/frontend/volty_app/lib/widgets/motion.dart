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

/// Kilau diagonal yang menyapu sesekali. `delay` (0..1 dari satu putaran) supaya tidak serempak.
class Shine extends StatefulWidget {
  const Shine({super.key, required this.child, this.delay = 0});

  final Widget child;
  final double delay;

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void initState() {
    super.initState();
    motion_paused.addListener(sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  void sync() {
    if (motion_paused.value || MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
      controller.value = 0;
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    motion_paused.removeListener(sync);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(foregroundPainter: _ShinePainter(controller, widget.delay), child: widget.child),
      );
}

class _ShinePainter extends CustomPainter {
  _ShinePainter(this.animation, this.delay) : super(repaint: animation);

  /// Bagian putaran yang dipakai untuk menyapu; sisanya diam.
  static const sweep = 0.3;

  final Animation<double> animation;
  final double delay;

  @override
  void paint(Canvas canvas, Size size) {
    if (!animation.isDismissed && animation.value > 0) {
      final t = (animation.value - delay) % 1.0;
      if (t > sweep) return;
      final band = size.width * 0.35;
      final x = -band + (size.width + band * 2) * Curves.easeInOutCubic.transform(t / sweep);
      final area = Rect.fromLTWH(x - band / 2, 0, band, size.height);
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.skew(-0.35, 0);
      canvas.translate(size.height * 0.18, 0);
      canvas.drawRect(
          area,
          Paint()
            ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x47FFFFFF), Color(0x00FFFFFF)])
                .createShader(area));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ShinePainter old) => old.delay != delay;
}
