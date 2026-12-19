import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Ikon Solar (Bold Duotone, 480 Design, CC BY 4.0) dari `assets/icons/<name>.svg`. Ukuran dan warna mengikuti
/// `IconTheme` kalau tidak diberikan, jadi bisa dipakai di tempat `Icon` dipakai (IconButton, prefixIcon, dan lain-lain).
/// Lapisan transparan di SVG tetap terbaca, karena warna dipasang dengan `srcIn` dan alfanya dipertahankan.
/// Gambar Solar memenuhi hampir seluruh kotak 24, lebih penuh daripada ikon Material atau Phosphor, jadi gambarnya
/// diperkecil ke [solar_fill] dari `size` supaya ukuran yang sama terlihat sama besar.
const solar_fill = 0.78;

class SolarIcon extends StatelessWidget {
  const SolarIcon(this.name, {super.key, this.size, this.color, this.semanticLabel});

  final String name;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    final base = color ?? theme.color ?? const Color(0xFF000000);
    final tint = theme.opacity == null ? base : base.withValues(alpha: base.a * theme.opacity!);
    return SizedBox.square(
      dimension: side,
      child: Center(
        child: SvgPicture.asset(
          'assets/icons/$name.svg',
          width: side * solar_fill,
          height: side * solar_fill,
          colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
          semanticsLabel: semanticLabel,
          excludeFromSemantics: semanticLabel == null,
        ),
      ),
    );
  }
}
