import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../theme.dart';
import 'progressive_blur.dart';

/// Permukaan kaca untuk setiap popup yang melayang di atas halaman (dialog, laci, menu, saran, toast, popup berita):
/// isi 62% tembus pandang dengan blur di belakangnya dan tepi putih tipis. Dengan kontras tinggi dari sistem,
/// isinya jadi 92% pekat supaya teks tetap terbaca.
const glass_alpha = 0.62;
const glass_alpha_high_contrast = 0.92;

class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.corners, this.fade, this.glass = false});

  final Widget child;

  /// Hanya saran pencarian yang berkaca; permukaan lain solid.
  final bool glass;

  /// Memudarkan kaca tanpa menghilangkan blurnya, lihat [GlassBlur].
  final Animation<double>? fade;

  /// Sudut permukaan; standarnya membulat di semua sisi (laci bawah hanya membulat di atas).
  final BorderRadius? corners;

  @override
  Widget build(BuildContext context) {
    final shape_corners = corners ?? BorderRadius.circular(radius);
    final alpha = !glass ? 1.0 : MediaQuery.highContrastOf(context) ? glass_alpha_high_contrast : glass_alpha;
    final body = Material(
      color: surface.withValues(alpha: alpha),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: shape_corners,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: child,
    );
    if (!glass) {
      final animation = fade;
      return animation == null ? body : FadeTransition(opacity: animation, child: body);
    }
    return GlassBlur(corners: shape_corners, fade: fade, child: body);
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
    pageBuilder: (sheet, animation, secondary_animation) => Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(width: double.infinity, child: builder(sheet)),
        ),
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
Future<T?> show_glass_dialog<T>(BuildContext context,
    {required WidgetBuilder builder,
    Color? barrier_color,
    double max_width = 480,
    Alignment alignment = Alignment.center}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrier_color ?? Colors.black26,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialog, animation, secondary_animation) {
      final side = MediaQuery.sizeOf(dialog).width < 600 ? 16.0 : 40.0;
      return Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: SafeArea(
          child: Padding(
            padding: MediaQuery.viewInsetsOf(dialog) + EdgeInsets.symmetric(horizontal: side, vertical: 24),
            child: Align(
              alignment: alignment,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: max_width),
                child: GlassSurface(fade: animation, child: builder(dialog)),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (dialog, animation, secondary_animation, child) => ScaleTransition(
      scale: Tween(begin: 0.96, end: 1.0)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );
}

/// Isi dialog berkaca: ikon, judul, isi, lalu tombol. Ikon, judul, dan isi menggulir kalau layar pendek atau papan
/// ketik terbuka; tombol tetap di bawah. Ikon selalu di atas judul dengan jarak tetap, tidak menimpa isi.
class GlassDialogBody extends StatelessWidget {
  const GlassDialogBody({super.key, this.icon, this.title, required this.content, this.actions = const []});

  final Widget? icon;
  final String? title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final heading = title;
    return Semantics(
      namesRoute: heading != null,
      label: heading,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 24, 24, actions.isEmpty ? 24 : 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  if (icon != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Center(child: icon)),
                  if (heading != null)
                    Text(heading,
                        textAlign: icon == null ? TextAlign.start : TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall),
                  content,
                ],
              ),
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
            ),
        ],
      ),
    );
  }
}

/// Kalender berkaca. `showDatePicker` memakai dialog bawaan yang tidak bisa diberi blur, jadi kalendernya sama
/// tetapi dibungkus [show_glass_dialog]; kotaknya diperkecil kalau layar lebih sempit daripada kalender.
Future<DateTime?> show_glass_date_picker(
  BuildContext context, {
  required DateTime initial_date,
  required DateTime first_date,
  required DateTime last_date,
  bool Function(DateTime date)? selectable_day_predicate,
  String? help_text,
}) {
  return show_glass_dialog<DateTime>(
    context,
    max_width: 600,
    builder: (dialog) => Theme(
      data: Theme.of(dialog).copyWith(
        datePickerTheme: const DatePickerThemeData(
          backgroundColor: Colors.transparent,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DatePickerDialog(
          initialDate: initial_date,
          firstDate: first_date,
          lastDate: last_date,
          selectableDayPredicate: selectable_day_predicate,
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          helpText: help_text,
          insetPadding: EdgeInsets.zero,
        ),
      ),
    ),
  );
}

/// Toast berkaca: SnackBar melayang yang kosong, dengan [GlassSurface] sebagai isinya. Tanpa clip (`Clip.none`)
/// karena clip di web membuat blur tidak melihat halaman.
void show_toast(ScaffoldMessengerState? messenger, String message) {
  if (messenger == null) return;
  final text = Theme.of(messenger.context).textTheme.bodyMedium!;
  messenger.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    clipBehavior: Clip.none,
    content: Center(
      child: GlassSurface(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(message, style: text.copyWith(color: ink)),
          ),
        ),
      ),
    ),
  ));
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
