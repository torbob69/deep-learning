import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

// ponytail: lapisan bertangga tipis; shader blur variabel (Impeller) kalau sambungannya terlihat di HP
const _layers = 8;

class ProgressiveBlur extends StatelessWidget {
  const ProgressiveBlur({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Stack(children: [
        for (var i = 0; i < _layers; i++)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: constraints.maxHeight * i / (_layers + 1),
            child: ClipRect(
              child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 0.6 + i * 0.7, sigmaY: 0.6 + i * 0.7), child: const SizedBox.expand()),
            ),
          ),
      ]),
    );
  }
}

/// Kaca untuk lapisan yang muncul di atas halaman (laci, menu, popup).
class GlassBlur extends StatelessWidget {
  const GlassBlur({super.key, required this.corners, required this.child, this.sigma = 18, this.fade});

  final BorderRadius corners;
  final double sigma;
  final Widget child;
  final Animation<double>? fade;

  @override
  Widget build(BuildContext context) {
    final glass = ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: child));
    final opacity = fade;
    if (opacity == null) return glass;
    return FadeTransition(opacity: opacity, child: glass);
  }
}
