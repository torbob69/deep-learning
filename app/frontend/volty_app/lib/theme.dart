import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

// Token dari app/DESIGN.md: gelap ala Twitch
const primary = Color(0xFF5B2C9E); // isi tombol (Amethyst)
const primary_strong = Color(0xFFA87FE6); // teks, garis grafik, dan fokus di atas gelap
const primary_soft = Color(0xFF1F1338);
const primary_edge = Color(0xFF3B2178); // tepi bawah tombol ungu
const outline_edge = Color(0xFF4A4A52); // garis dan tepi bawah tombol outline
const well = Color(0xFF121215); // dasar isian teks, lebih gelap daripada kartu
const hint = Color(0xFF6E6E78);
const background = Color(0xFF0E0E10);
// latar sidebar, sedikit lebih gelap daripada panel utama yang menumpang di atasnya
const shell = Color(0xFF070708);
const surface = Color(0xFF18181B);
const surface_violet = Color(0xFF1F1F23); // permukaan terangkat
const ink = Color(0xFFEFEFF1); // teks utama
const muted = Color(0xFFADADB8);
const border = Color(0xFF2F2F35);
const radius = 10.0;
const panel_radius = 14.0;

// Warna hanya untuk arah harga, grafik, dan panah sentimen; teks lainnya putih.
// Hijau dan merah sama dengan petak peta sektor. Isi (petak, badan lilin, batang, volume) memakai gain/loss;
// teks, garis, dan panah di atas gelap memakai gain_text/loss_text, warna yang sama dengan lebih terang (>= 4,5:1)
const gain = Color(0xFF1E5645);
const loss = Color(0xFF7C3440);
const gain_text = Color(0xFF55C4A2);
const loss_text = Color(0xFFE7556E);
const on_gain = Color(0xFFF2FAF7);
const on_loss = Color(0xFFFBEFF1);
const gain_edge = Color(0xFF123A2F);
const loss_edge = Color(0xFF55222B);
const star_color = Color(0xFFFFC83D); // bintang watchlist yang aktif

const button_radius = 12.0;
const button_height = 44.0;
const button_height_large = 52.0;

class _ChunkyPainter extends CustomPainter {
  const _ChunkyPainter({required this.face, required this.edge, required this.outlined, required this.pressed});

  final Color face;
  final Color edge;
  final bool outlined;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final top = pressed ? 2.0 : 0.0;
    final bottom_edge = pressed ? 1.0 : 3.0;
    final outer = RRect.fromLTRBR(0, top, size.width, size.height, const Radius.circular(button_radius));
    final face_box = RRect.fromLTRBR(
      0, top, size.width, size.height - bottom_edge, const Radius.circular(button_radius));
    if (!outlined) {
      canvas.drawRRect(outer, Paint()..color = edge);
      canvas.drawRRect(face_box, Paint()..color = face);
      return;
    }
    final inner = RRect.fromLTRBR(
      1, top + 1, size.width - 1, size.height - bottom_edge, const Radius.circular(button_radius - 1));
    final ring = Path.combine(PathOperation.difference, Path()..addRRect(outer), Path()..addRRect(inner));
    canvas.drawPath(ring, Paint()..color = edge);
  }

  @override
  bool shouldRepaint(_ChunkyPainter old) =>
      face != old.face || edge != old.edge || outlined != old.outlined || pressed != old.pressed;
}

/// Tombol "chunky": tepi bawah 3 px lebih gelap; saat ditekan turun 2 px dan tepinya menyusut jadi 1 px.
ButtonStyle chunky_style({
  required Color face,
  required Color edge,
  required Color foreground,
  bool outlined = false,
  double height = button_height,
  double min_width = 44,
}) {
  return ButtonStyle(
    backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
    foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) ? muted : foreground),
    shape: WidgetStateProperty.resolveWith(
      (states) => RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(button_radius)),
        side: states.contains(WidgetState.focused) ? const BorderSide(color: ink, width: 2) : BorderSide.none,
      ),
    ),
    minimumSize: WidgetStatePropertyAll(Size(min_width, height)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
    backgroundBuilder: (context, states, child) {
      final disabled = states.contains(WidgetState.disabled);
      return CustomPaint(
        painter: _ChunkyPainter(
          face: disabled ? surface_violet : face,
          edge: disabled ? well : edge,
          outlined: outlined && !disabled,
          pressed: states.contains(WidgetState.pressed),
        ),
        child: child,
      );
    },
    foregroundBuilder: (context, states, child) {
      final pressed = states.contains(WidgetState.pressed);
      return Padding(padding: EdgeInsets.only(top: pressed ? 2 : 0, bottom: pressed ? 1 : 3), child: child);
    },
  );
}

ButtonStyle filled_chunky_style({double height = button_height}) =>
    chunky_style(face: primary, edge: primary_edge, foreground: Colors.white, height: height);

ButtonStyle outlined_chunky_style({double height = button_height}) =>
    chunky_style(face: Colors.transparent, edge: outline_edge, foreground: ink, outlined: true, height: height);

ButtonStyle buy_button_style({double height = button_height_large}) =>
    chunky_style(face: gain, edge: gain_edge, foreground: on_gain, height: height, min_width: 130);

ButtonStyle sell_button_style({double height = button_height_large}) =>
    chunky_style(face: loss, edge: loss_edge, foreground: on_loss, height: height, min_width: 130);

class InsetWellBorder extends OutlineInputBorder {
  const InsetWellBorder({this.focused = false})
      : super(borderRadius: const BorderRadius.all(Radius.circular(4)), borderSide: BorderSide.none);

  final bool focused;

  @override
  OutlineInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => this;

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => null;

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => null;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final box = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    canvas.save();
    canvas.clipRRect(box);
    final shade = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x8C000000), Color(0x00000000)],
      ).createShader(Rect.fromLTWH(rect.left, rect.top, rect.width, 5));
    canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, 5), shade);
    canvas.restore();
    if (!focused) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = primary_strong;
    canvas.drawRRect(box.deflate(0.5), line);
  }
}

/// Kolom pencarian tetap berbingkai; semua isian lain memakai InsetWellBorder.
final search_border = OutlineInputBorder(
  borderRadius: BorderRadius.circular(radius),
  borderSide: const BorderSide(color: border),
);
final search_focus_border = search_border.copyWith(borderSide: const BorderSide(color: primary_strong, width: 1.5));

// garis perbandingan saham; hijau dan merah tidak dipakai karena sudah berarti naik/turun
const compare_colors = [primary_strong, ink, Color(0xFFF0B95A), Color(0xFF5BB8E8)];

// peta sektor: warna gelap supaya teks ink di atasnya tetap >= 4,5:1; violet hanya untuk pilihan
const heat_gain = gain;
const heat_loss = loss;

// satu keluarga huruf, sama dengan dashboard Railway
const font_family = 'Inter';

const tabular = [FontFeature.tabularFigures()];

// satu-satunya ukuran huruf di aplikasi (app/DESIGN.md)
const size_meta = 13.0;
const size_body = 15.0;
const size_heading = 17.0;
const size_title = 22.0;
const size_hero = 28.0;

// 11 sektor GICS; tidak diberi warna sendiri supaya warna hanya berarti naik/turun
const sector_names = [
  'Information Technology',
  'Communication Services',
  'Consumer Discretionary',
  'Consumer Staples',
  'Financials',
  'Health Care',
  'Energy',
  'Industrials',
  'Materials',
  'Real Estate',
  'Utilities',
];

const _short_sectors = {
  'Information Technology': 'Tech',
  'Communication Services': 'Comms',
  'Consumer Discretionary': 'Discretionary',
  'Consumer Staples': 'Staples',
  'Health Care': 'Health',
};

String short_sector(String name) => _short_sectors[name] ?? name;

/// Jarak huruf Inter menurut ukurannya (rumus "dynamic metrics" dari pembuat Inter).
double tracking(double size) => size * (-0.0223 + 0.185 * exp(-0.1745 * size));

/// Nama "volty" di sidebar: potongan display Inter (opsz 32), berat 380, tracking -3,0% (pilihan C di brand/index.html).
const wordmark_style = TextStyle(
  fontFamily: font_family,
  fontSize: 20,
  height: 1,
  fontWeight: FontWeight.w400,
  fontVariations: [FontVariation('wght', 380), FontVariation('opsz', 32)],
  letterSpacing: -0.6,
  color: ink,
);

/// Judul besar sengaja ringan (pilihan pengguna); judul bagian dan label memakai 500.
const title_weight = FontWeight(450);

/// Angka (dan judul, dengan weight). Satu keluarga huruf dengan seluruh aplikasi.
TextStyle display_style(double size, {FontWeight? weight, Color color = ink, double height = 1.2}) {
  return TextStyle(
    fontFamily: font_family,
    fontFeatures: tabular,
    fontSize: size,
    // angka besar sengaja tidak ditebalkan; ukurannya sudah cukup. Judul memberi weight sendiri
    fontWeight: weight ?? (size >= size_heading ? FontWeight.w400 : FontWeight.w500),
    // bobot di antara ratusan harus diminta langsung ke sumbu font variabelnya
    fontVariations: weight == title_weight ? const [FontVariation('wght', 450)] : null,
    height: height,
    letterSpacing: tracking(size),
    color: color,
  );
}

ThemeData volty_theme() {
  TextStyle style(double size, FontWeight weight, double height, [Color color = ink]) =>
      TextStyle(fontFamily: font_family, fontSize: size, fontWeight: weight, height: height, letterSpacing: tracking(size), color: color);
  const pill = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(radius)));
  final focus_side = WidgetStateProperty.resolveWith<BorderSide?>(
    (states) => states.contains(WidgetState.focused) ? const BorderSide(color: ink, width: 2) : null,
  );
  final label = style(size_body, FontWeight.w500, 1.3);

  final inputs = InputDecorationTheme(
    isDense: true,
    filled: true,
    fillColor: well,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10.5),
    constraints: const BoxConstraints(minHeight: 44),
    hintStyle: const TextStyle(color: hint),
    border: const InsetWellBorder(),
    enabledBorder: const InsetWellBorder(),
    focusedBorder: const InsetWellBorder(focused: true),
  );

  return ThemeData(
    useMaterial3: true,
    // tanpa riak dan kilau Material; umpan balik cukup lewat warna hover dan tekan
    splashFactory: NoSplash.splashFactory,
    menuTheme: const MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(surface),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(BorderSide(color: border)),
        shape: WidgetStatePropertyAll(pill),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: surface, shape: pill),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: surface_violet,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      textStyle: style(size_meta, FontWeight.w400, 1.4),
    ),
    fontFamily: font_family,
    scaffoldBackgroundColor: background,
    colorScheme: const ColorScheme.dark(
      primary: primary,
      onPrimary: Colors.white,
      secondaryContainer: primary_soft,
      onSecondaryContainer: ink,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
    ),
    textTheme: TextTheme(
      // headlineLarge juga dipakai kepala date picker
      headlineLarge: display_style(size_hero),
      headlineSmall: display_style(size_title, weight: title_weight),
      titleLarge: style(size_heading, FontWeight.w500, 1.3),
      titleMedium: style(size_body, FontWeight.w500, 1.35),
      // bodyLarge dipakai isian teks, menu, dan ListTile
      bodyLarge: style(size_body, FontWeight.w400, 1.5),
      bodyMedium: style(size_body, FontWeight.w400, 1.5),
      bodySmall: style(size_meta, FontWeight.w400, 1.45, muted),
      labelLarge: label,
      labelMedium: style(size_meta, FontWeight.w500, 1.3),
      // judul kolom tabel, label isian, dan judul kelompok
      labelSmall: style(size_meta, FontWeight.w500, 1.4, muted),
    ),
    filledButtonTheme: FilledButtonThemeData(style: filled_chunky_style().copyWith(textStyle: WidgetStatePropertyAll(label))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: outlined_chunky_style().copyWith(textStyle: WidgetStatePropertyAll(label))),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary_strong,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: label,
      ).copyWith(side: focus_side),
    ),
    inputDecorationTheme: inputs,
    dropdownMenuTheme: DropdownMenuThemeData(inputDecorationTheme: inputs),
    chipTheme: const ChipThemeData(
      shape: pill,
      side: BorderSide(color: border),
      selectedColor: primary_soft,
      backgroundColor: surface,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary, linearTrackColor: primary_soft),
  );
}

MaterialColor _single(Color color) => MaterialColor(color.toARGB32(), {
  for (final shade in [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950]) shade: color,
});

/// Token Wind: nama di sini dipakai di className, mis. `bg-surface text-ink border-line`.
WindThemeData volty_wind_theme() {
  return WindThemeData(
    brightness: Brightness.dark,
    syncWithSystem: false,
    colors: {
      'app': _single(background),
      'shell': _single(shell),
      'surface': _single(surface),
      'raised': _single(surface_violet),
      'ink': _single(ink),
      'muted': _single(muted),
      'line': _single(border),
      'brand': _single(primary),
      'brand-strong': _single(primary_strong),
      'brand-soft': _single(primary_soft),
      'gain': _single(gain),
      'loss': _single(loss),
      'gain-edge': _single(gain_edge),
      'loss-edge': _single(loss_edge),
      'on-gain': _single(on_gain),
      'on-loss': _single(on_loss),
      'gain-text': _single(gain_text),
      'loss-text': _single(loss_text),
      'star': _single(star_color),
    },
    fontFamilies: {'sans': font_family},
    fontSizes: {'meta': size_meta, 'body': size_body, 'heading': size_heading, 'title': size_title, 'hero': size_hero},
    borderRadius: {'DEFAULT': radius, 'panel': panel_radius},
  );
}
