import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'trade_bird.dart';
import 'volty_error.dart';

const cry_loop_seconds = 6.0;

const _art_width = 205.0;
const _art_height = 160.0;
const _glint_seconds = 3.0;

const _tear_fill = Color(0xFF9CC8FF);
const _tear_edge = Color(0xFF5E93DA);
const _near_wing_color = Color(0xFFEADFFF);

const _lift_stops = [(0.0, 0.0), (0.14, -3.0), (0.2, 0.0), (1.0, 0.0)];
const _shift_stops = [(0.0, 0.0), (0.6, -1.0), (1.0, 0.0)];
const _tilt_stops = [(0.0, 4.0), (0.6, 5.0), (1.0, 4.0)];
const _wing_stops = [(0.0, 0.0), (0.36, 0.0), (0.44, -9.0), (0.54, 37.0), (0.62, 40.0), (0.7, 34.0), (0.8, 0.0), (1.0, 0.0)];
const _tear_opacity_stops = [(0.0, 0.0), (0.04, 0.0), (0.16, 1.0), (0.66, 1.0), (0.82, 0.0), (1.0, 0.0)];
const _tear_drop_stops = [(0.0, -3.0), (0.04, -3.0), (0.16, 0.0), (0.66, 22.0), (0.82, 34.0), (1.0, 34.0)];
const _tear_slide_stops = [(0.0, 0.0), (0.16, 0.0), (0.66, 2.0), (0.82, 3.0), (1.0, 3.0)];
const _tear_scale_stops = [(0.0, 0.3), (0.04, 0.3), (0.16, 1.0), (0.66, 1.0), (0.82, 0.9), (1.0, 0.9)];

final _tear_path = Path()
  ..moveTo(0, -8)
  ..cubicTo(3, -3, 6, 0, 6, 3.5)
  ..arcToPoint(const Offset(-6, 3.5), radius: const Radius.circular(6))
  ..cubicTo(-6, 0, -3, -3, 0, -8)
  ..close();
final _glint_path = Path()
  ..moveTo(188.5, 151.5)
  ..quadraticBezierTo(194.5, 156, 200.5, 151.5);

double _sample(List<(double, double)> stops, double phase) {
  for (var i = 1; i < stops.length; i++) {
    if (phase <= stops[i].$1) {
      final span = stops[i].$1 - stops[i - 1].$1;
      final t = bird_ease((phase - stops[i - 1].$1) / span);
      return stops[i - 1].$2 + (stops[i].$2 - stops[i - 1].$2) * t;
    }
  }
  return stops.last.$2;
}

void _rotate_about(Canvas canvas, double x, double y, double degrees) {
  canvas.translate(x, y);
  canvas.rotate(degrees * pi / 180);
  canvas.translate(-x, -y);
}

class _CryPainter extends CustomPainter {
  _CryPainter(this.seconds, {required this.still}) : super(repaint: seconds);

  final ValueNotifier<double> seconds;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = (seconds.value % cry_loop_seconds) / cry_loop_seconds;
    final lift = still ? 0.0 : _sample(_lift_stops, phase);
    final shift = still ? 0.0 : _sample(_shift_stops, phase);
    final tilt = still ? 4.0 : _sample(_tilt_stops, phase);
    final wing = still ? 0.0 : _sample(_wing_stops, phase);
    final glint_phase = (seconds.value % _glint_seconds) / _glint_seconds;
    final glint = still ? 1.0 : 0.725 - 0.275 * cos(2 * pi * glint_phase);

    // CustomPaint tidak memotong sendiri; tanpa ini gambar yang melewati kotaknya menimpa widget di sekitarnya
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / _art_width);
    canvas.translate(-30, -56);

    canvas.translate(shift, lift);
    _rotate_about(canvas, 130, 195, tilt);

    canvas.drawPath(bird_far_wing, Paint()..color = wing_far_color);
    canvas.drawPath(bird_beak, Paint()..color = primary_strong);
    canvas.drawPath(bird_body, Paint()..color = const Color(0xFFFFFFFF));

    final eye = RRect.fromRectAndRadius(const Rect.fromLTWH(190, 133, 9, 17), const Radius.circular(4.5));
    canvas.drawRRect(eye, Paint()..color = primary_soft);

    canvas.drawPath(
      _glint_path,
      Paint()
        ..color = _tear_fill.withValues(alpha: glint)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    _paint_tear(canvas, phase);

    canvas.save();
    _rotate_about(canvas, 152, 150, wing);
    final near_wing = Paint()..color = _near_wing_color;
    canvas.drawPath(bird_near_wing, near_wing);
    canvas.drawPath(
      bird_near_wing,
      Paint()
        ..color = _near_wing_color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  void _paint_tear(Canvas canvas, double phase) {
    final opacity = still ? 1.0 : _sample(_tear_opacity_stops, phase);
    if (opacity <= 0) return;
    final slide = still ? 1.0 : _sample(_tear_slide_stops, phase);
    final drop = still ? 10.0 : _sample(_tear_drop_stops, phase);
    final scale = still ? 1.0 : _sample(_tear_scale_stops, phase);
    canvas.save();
    canvas.translate(195, 152);
    canvas.scale(1.35);
    canvas.translate(slide, drop);
    canvas.scale(scale);
    canvas.drawPath(_tear_path, Paint()..color = _tear_fill.withValues(alpha: opacity));
    canvas.drawPath(
      _tear_path,
      Paint()
        ..color = _tear_edge.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CryPainter old) => old.still != still;
}

/// Burung yang menangis pelan dalam putaran 6 detik: kepala miring, satu air mata, satu kali mengusap dengan sayap, lalu jeda.
/// Dengan animasi dimatikan sistem ia diam, air matanya tetap di tempat, dan tidak ada Ticker yang berjalan.
class CryingBird extends StatefulWidget {
  const CryingBird({super.key, this.width = 112});

  final double width;

  @override
  State<CryingBird> createState() => CryingBirdState();
}

class CryingBirdState extends State<CryingBird> with SingleTickerProviderStateMixin {
  final seconds = ValueNotifier<double>(0);
  late final Ticker ticker = createTicker((elapsed) => seconds.value = elapsed.inMicroseconds / 1e6);
  var still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      ticker.stop();
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        child: SizedBox(
          width: widget.width,
          child: AspectRatio(
            aspectRatio: _art_width / _art_height,
            child: RepaintBoundary(child: CustomPaint(painter: _CryPainter(seconds, still: still))),
          ),
        ),
      ),
    );
  }
}
