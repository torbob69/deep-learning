import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'progressive_blur.dart';

/// Permukaan kaca untuk menu dan popup yang muncul di atas halaman: isi tembus pandang dengan blur
/// di belakangnya, supaya grafik di bawahnya tetap terasa. Sama dengan popup berita harian.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.corners});

  final Widget child;

  /// Sudut permukaan; standarnya membulat di semua sisi (laci bawah hanya membulat di atas).
  final BorderRadius? corners;

  @override
  Widget build(BuildContext context) {
    final shape_corners = corners ?? BorderRadius.circular(radius);
    return GlassBlur(
      corners: shape_corners,
      child: Material(
        color: surface.withValues(alpha: 0.62),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: shape_corners,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: child,
      ),
    );
  }
}

/// Tombol dengan menu dropdown berkaca. Panel `MenuAnchor` bawaan tidak menampilkan lapisan blur,
/// jadi menunya digambar sendiri di overlay (sama dengan saran pencarian). Esc atau ketukan di luar menutupnya.
class GlassMenuButton extends StatefulWidget {
  const GlassMenuButton({super.key, required this.button, required this.items});

  /// Tombol pemicu; panggil `toggle` untuk membuka atau menutup menu.
  final Widget Function(BuildContext context, VoidCallback toggle) button;
  final List<Widget> Function(VoidCallback close) items;

  @override
  State<GlassMenuButton> createState() => _GlassMenuButtonState();
}

class _GlassMenuButtonState extends State<GlassMenuButton> {
  final link = LayerLink();
  final portal = OverlayPortalController();

  void toggle() => portal.isShowing ? portal.hide() : portal.show();

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: link,
      child: OverlayPortal(
        controller: portal,
        overlayChildBuilder: (context) => Stack(children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: portal.hide)),
          CompositedTransformFollower(
            link: link,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 6),
            child: Align(
              alignment: Alignment.topLeft,
              child: Focus(
                autofocus: true,
                onKeyEvent: (node, event) {
                  if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
                    portal.hide();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: GlassSurface(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: IntrinsicWidth(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 160),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: widget.items(portal.hide)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
        child: widget.button(context, toggle),
      ),
    );
  }
}

/// Satu baris pilihan di menu berkaca.
class GlassMenuItem extends StatelessWidget {
  const GlassMenuItem(this.label, {super.key, required this.selected, required this.on_tap});

  final String label;
  final bool selected;
  final VoidCallback on_tap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: on_tap,
        hoverColor: surface_violet,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Text(label,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(color: selected ? primary_strong : ink)),
        ),
      ),
    );
  }
}
