import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../theme.dart';
import 'progressive_blur.dart';

/// Permukaan kaca untuk menu dan popup yang muncul di atas halaman: isi tembus pandang dengan blur
/// di belakangnya, supaya grafik di bawahnya tetap terasa. Sama dengan popup berita harian.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.corners, this.fade});

  final Widget child;

  /// Memudarkan kaca tanpa menghilangkan blurnya, lihat [GlassBlur].
  final Animation<double>? fade;

  /// Sudut permukaan; standarnya membulat di semua sisi (laci bawah hanya membulat di atas).
  final BorderRadius? corners;

  @override
  Widget build(BuildContext context) {
    final shape_corners = corners ?? BorderRadius.circular(radius);
    return GlassBlur(
      corners: shape_corners,
      fade: fade,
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

/// Laci bawah berkaca. `showModalBottomSheet` membungkus isinya dengan ClipRect, dan di web itu menjadi
/// `clip-path` yang membuat `backdrop-filter` tidak melihat halaman di belakangnya, jadi laci dibuat dari dialog
/// biasa yang meluncur dari bawah tanpa clip.
Future<void> show_glass_sheet(BuildContext context, {required WidgetBuilder builder, Color? barrier_color}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrier_color ?? Colors.black12,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (sheet, animation, secondary_animation) => SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(width: double.infinity, child: builder(sheet)),
      ),
    ),
    transitionBuilder: (sheet, animation, secondary_animation, child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );
}

/// Dialog berkaca untuk layar lebar. Dialog bawaan memudar masuk dengan opacity di atas seluruh isinya, dan di web
/// itu membuat `backdrop-filter` tidak melihat halaman, jadi dialog ini hanya membesar sedikit sementara kacanya
/// dipudarkan oleh [GlassSurface] sendiri.
Future<void> show_glass_dialog(BuildContext context,
    {required WidgetBuilder builder, Color? barrier_color, double max_width = 480}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrier_color ?? Colors.black26,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialog, animation, secondary_animation) => SafeArea(
      child: Padding(
        padding: MediaQuery.viewInsetsOf(dialog) + const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: max_width),
            child: GlassSurface(fade: animation, child: builder(dialog)),
          ),
        ),
      ),
    ),
    transitionBuilder: (dialog, animation, secondary_animation, child) => ScaleTransition(
      scale: Tween(begin: 0.96, end: 1.0)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );
}

/// Tombol dengan menu dropdown berkaca. Panel `MenuAnchor` bawaan tidak menampilkan lapisan blur,
/// jadi menunya digambar sendiri di overlay (sama dengan saran pencarian). Esc atau ketukan di luar menutupnya.
class GlassMenuButton extends StatefulWidget {
  const GlassMenuButton({super.key, required this.button, required this.items, this.above = false});

  /// Tombol pemicu; panggil `toggle` untuk membuka atau menutup menu.
  final Widget Function(BuildContext context, VoidCallback toggle) button;
  final List<Widget> Function(VoidCallback close) items;

  /// Menu terbuka di atas tombol, mis. untuk tombol di dasar sidebar.
  final bool above;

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
            targetAnchor: widget.above ? Alignment.topLeft : Alignment.bottomLeft,
            followerAnchor: widget.above ? Alignment.bottomLeft : Alignment.topLeft,
            offset: Offset(0, widget.above ? -6 : 6),
            child: Align(
              alignment: widget.above ? Alignment.bottomLeft : Alignment.topLeft,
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
                  child: WDiv(
                    className: 'py-1.5',
                    child: IntrinsicWidth(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 160),
                        child: WDiv(className: 'flex flex-col items-stretch', children: widget.items(portal.hide)),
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
        child: WDiv(
          className: 'px-3.5 py-[11px]',
          child: Text(label,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(color: selected ? primary_strong : ink)),
        ),
      ),
    );
  }
}
