import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'progressive_blur.dart';

/// Bar bawah HP: blur yang menguat bertahap ke bawah, tepi atasnya memudar tanpa garis.
class GlassBar extends StatelessWidget {
  const GlassBar({super.key, required this.child});

  // daerah di atas ikon tempat blur mulai muncul
  static const fade = 48.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = fade + 56 + MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: ProgressiveBlur())),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.55, 1],
                    colors: [background.withValues(alpha: 0), background.withValues(alpha: 0.28), background.withValues(alpha: 0.55)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(child: child),
            ),
          ),
        ],
      ),
    );
  }
}
