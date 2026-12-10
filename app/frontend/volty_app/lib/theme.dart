import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

// Token dari app/DESIGN.md: gelap ala Twitch
const primary = Color(0xFF5E35B1); // isi tombol
const primary_strong = Color(0xFF9D7BEA); // teks, garis grafik, dan fokus di atas gelap
const primary_soft = Color(0xFF201540);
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
const star_color = Color(0xFFFFC83D); // bintang watchlist yang aktif

// Pasangan Binance (DESIGN.md bagian 9) hanya untuk tombol arah order: Buy, Sell, Next, Confirm.
// Label di atasnya gelap: on_bright di #0ECB81 9,1:1, di #F6465D 5,5:1 (putih hanya 2,2 dan 3,6).
const gain_bright = Color(0xFF0ECB81);
const loss_bright = Color(0xFFF6465D);
const on_bright = Color(0xFF0E0E10);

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
TextStyle display_style(double size, {FontWeight? weight, Color color = ink}) {
  return TextStyle(
    fontFamily: font_family,
    fontFeatures: tabular,
    fontSize: size,
    // angka besar sengaja tidak ditebalkan; ukurannya sudah cukup. Judul memberi weight sendiri
    fontWeight: weight ?? (size >= size_heading ? FontWeight.w400 : FontWeight.w500),
    // bobot di antara ratusan harus diminta langsung ke sumbu font variabelnya
    fontVariations: weight == title_weight ? const [FontVariation('wght', 450)] : null,
    height: 1.2,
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
  const min_size = Size(44, 40);
  const button_shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  const button_padding = EdgeInsets.symmetric(horizontal: 16);
  final label = style(size_body, FontWeight.w500, 1.3);
  final input_border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: const BorderSide(color: border),
  );

  final inputs = InputDecorationTheme(
    isDense: true,
    // 16.5 membuat isian teks setinggi DropdownMenu (56) di baris yang sama
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16.5),
    hintStyle: const TextStyle(color: muted),
    border: input_border,
    enabledBorder: input_border,
    focusedBorder: input_border.copyWith(borderSide: const BorderSide(color: primary_strong, width: 1.5)),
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
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: surface_violet,
        disabledForegroundColor: muted,
        shape: button_shape,
        minimumSize: min_size,
        padding: button_padding,
        textStyle: label,
      ).copyWith(side: focus_side),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: border),
        shape: button_shape,
        minimumSize: min_size,
        padding: button_padding,
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary_strong,
        shape: button_shape,
        minimumSize: min_size,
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
      'gain-text': _single(gain_text),
      'loss-text': _single(loss_text),
      'buy': _single(gain_bright),
      'sell': _single(loss_bright),
      'star': _single(star_color),
    },
    fontFamilies: {'sans': font_family},
    fontSizes: {'meta': size_meta, 'body': size_body, 'heading': size_heading, 'title': size_title, 'hero': size_hero},
    borderRadius: {'DEFAULT': radius, 'panel': panel_radius},
  );
}
