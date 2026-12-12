import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'trade_bird.dart';
import 'volty_error.dart';

const waiting_clock_seconds = 6.0;
const _blink_seconds = 4.0;
const _art_width = 275.0;
const _art_height = 175.0;
const _still_hand_angle = pi / 3;

class _WaitingPainter extends CustomPainter {
  _WaitingPainter(this.seconds, {required this.still}) : super(repaint: seconds);

  final ValueNotifier<double> seconds;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / _art_width);
    canvas.translate(-10, -40);

    canvas.drawLine(
      const Offset(14, 200),
      const Offset(262, 200),
      Paint()
        ..color = outline_edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    _paint_bird(canvas);
    _paint_clock(canvas);
  }

  void _paint_bird(Canvas canvas) {
    final feet = Paint()
      ..color = primary_strong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(110, 184), const Offset(110, 200), feet);
    canvas.drawLine(const Offset(136, 182), const Offset(136, 200), feet);

    canvas.drawPath(bird_far_wing, Paint()..color = wing_far_color);
    canvas.drawPath(bird_beak, Paint()..color = primary_strong);
    final white = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawPath(bird_body, white);
    canvas.drawPath(bird_near_wing, white);

    final phase = (seconds.value % _blink_seconds) / _blink_seconds;
    var eye_open = 1.0;
    if (!still && phase > 0.92) {
      final blink = (phase - 0.92) / 0.08;
      eye_open = 0.1 + 0.9 * (2 * blink - 1).abs();
    }
    canvas.save();
    canvas.translate(194.5, 138.5);
    canvas.scale(1, eye_open);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -8.5, 9, 17), const Radius.circular(4.5)),
      Paint()..color = primary,
    );
    canvas.restore();
  }

  void _paint_clock(Canvas canvas) {
    canvas.save();
    canvas.translate(262, 108);
    canvas.drawCircle(Offset.zero, 19, Paint()..color = surface_violet);
    canvas.drawCircle(
      Offset.zero,
      19,
      Paint()
        ..color = primary_strong
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final hand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -11), Offset.zero, hand..color = ink);
    final angle = still ? _still_hand_angle : 2 * pi * (seconds.value % waiting_clock_seconds) / waiting_clock_seconds;
    canvas.rotate(angle);
    canvas.drawLine(const Offset(0, 3), const Offset(0, -12), hand..color = primary_strong);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WaitingPainter old) => old.still != still;
}

/// The volty bird on a thin perch, watching a small clock whose hand turns. With animations off the bird and hand stay
/// still and no Ticker runs.
class WaitingBird extends StatefulWidget {
  const WaitingBird({super.key, this.width = 230});

  final double width;

  @override
  State<WaitingBird> createState() => _WaitingBirdState();
}

class _WaitingBirdState extends State<WaitingBird> with SingleTickerProviderStateMixin {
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
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.width),
          child: AspectRatio(
            aspectRatio: _art_width / _art_height,
            child: RepaintBoundary(child: CustomPaint(painter: _WaitingPainter(seconds, still: still))),
          ),
        ),
      ),
    );
  }
}
