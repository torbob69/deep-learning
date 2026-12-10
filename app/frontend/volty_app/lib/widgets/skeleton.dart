import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../theme.dart';

/// Kerangka abu-abu yang meniru bentuk isi selagi dimuat. Berdenyut pelan; diam kalau gerak dikurangi.
class Skeleton extends StatelessWidget {
  const Skeleton._(this.child);

  /// Beberapa baris teks.
  Skeleton.lines([int count = 3])
      : this._(WDiv(className: 'flex flex-col items-start gap-2.5 axis-max', children: [
          for (var i = 0; i < count; i++) _bar(i == count - 1 ? 0.55 : 1),
        ]));

  /// Baris daftar saham: logo bulat, nama dua baris, angka di kanan.
  Skeleton.rows([int count = 6])
      : this._(WDiv(className: 'flex flex-col items-center gap-[18px] axis-max', children: [
          for (var i = 0; i < count; i++)
            WDiv(className: 'flex flex-row items-center gap-3 axis-max', children: [
              const _Bone(width: 32, height: 32, corner: 16),
              Expanded(
                child: WDiv(className: 'flex flex-col items-start gap-1.5', children: [
                  _bar(0.35),
                  _bar(0.6, 10),
                ]),
              ),
              const _Bone(width: 64, height: 14),
            ]),
        ]));

  /// Berita: logo, baris kecil, lalu judul.
  Skeleton.news([int count = 4])
      : this._(WDiv(className: 'flex flex-col items-center gap-[30px] axis-max', children: [
          for (var i = 0; i < count; i++)
            WDiv(className: 'flex flex-row items-start gap-3 axis-max', children: [
              const _Bone(width: 40, height: 40, corner: 20),
              Expanded(
                child: WDiv(className: 'flex flex-col items-start gap-2', children: [
                  _bar(0.3, 10),
                  _bar(1, 16),
                  _bar(i.isEven ? 0.7 : 0.45, 16),
                ]),
              ),
            ]),
        ]));

  /// Bidang utuh: grafik, peta sektor, isian.
  Skeleton.block(double height) : this._(_Bone(width: double.infinity, height: height, corner: radius));

  final Widget child;

  static Widget _bar(double share, [double height = 14]) => FractionallySizedBox(
      alignment: Alignment.centerLeft, widthFactor: share, child: _Bone(width: double.infinity, height: height));

  @override
  Widget build(BuildContext context) =>
      Semantics(label: 'Loading', child: ExcludeSemantics(child: _Pulse(child: child)));
}

class _Bone extends StatelessWidget {
  const _Bone({required this.width, required this.height, this.corner = 4});

  final double width;
  final double height;
  final double corner;

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: surface_violet, borderRadius: BorderRadius.circular(corner)));
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});

  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller
        ..stop()
        ..value = 1;
    } else if (!controller.isAnimating) {
      controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut)),
      child: widget.child);
}
