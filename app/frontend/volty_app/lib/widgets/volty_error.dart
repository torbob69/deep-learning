import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

const _pole_color = Color(0xFF3A3A42);
const _wing_far = Color(0xFFE9DDFF);
const _static_seconds = 1.04;

Path parse_svg_path(String data) {
  final tokens = RegExp(r'[A-Za-z]|-?\d*\.?\d+').allMatches(data).map((match) => match.group(0)!).toList();
  final path = Path();
  var index = 0;
  var command = '';
  var x = 0.0;
  var y = 0.0;

  double next_number() => double.parse(tokens[index++]);

  while (index < tokens.length) {
    if (RegExp(r'[A-Za-z]').hasMatch(tokens[index])) command = tokens[index++];
    switch (command) {
      case 'M':
        x = next_number();
        y = next_number();
        path.moveTo(x, y);
        command = 'L';
      case 'L':
        x = next_number();
        y = next_number();
        path.lineTo(x, y);
      case 'H':
        x = next_number();
        path.lineTo(x, y);
      case 'V':
        y = next_number();
        path.lineTo(x, y);
      case 'Q':
        final cx = next_number();
        final cy = next_number();
        x = next_number();
        y = next_number();
        path.quadraticBezierTo(cx, cy, x, y);
      case 'C':
        final c1x = next_number();
        final c1y = next_number();
        final c2x = next_number();
        final c2y = next_number();
        x = next_number();
        y = next_number();
        path.cubicTo(c1x, c1y, c2x, c2y, x, y);
      case 'Z':
        path.close();
    }
  }
  return path;
}

final bird_far_wing = parse_svg_path('M120 150C110 118 116 88 134 66C138 96 146 124 156 146Z');
final bird_beak = parse_svg_path('M206 136C218 135 228 140 229 146C229 152 218 155 206 152Z');
final bird_body = parse_svg_path(
    'M64 168C86 150 120 142 150 146C162 128 184 120 202 128C214 134 216 148 208 156C198 166 182 170 168 172C140 190 104 194 72 186C60 194 48 196 36 196C46 188 54 178 64 168Z');
final bird_near_wing = parse_svg_path('M140 150C150 112 176 86 210 74C200 110 182 136 166 154Z');
final _cable_left = parse_svg_path('M12 48Q56 100 100 104');
final _cable_loose = parse_svg_path('M100 104Q124 106 138 124');
final _cable_hanging = parse_svg_path('M228 48Q196 94 174 120');
final _plug_prongs = parse_svg_path('M143 122.5H151M143 127H151');
final _spark_cross = parse_svg_path('M0-8V8M-8 0H8M-5.5-5.5L5.5 5.5M-5.5 5.5L5.5-5.5');

double _phase(double seconds, double period, [double offset = 0]) => ((seconds + offset) / period) % 1.0;

double _blink_scale(double phase) {
  if (phase < 0.92 || phase >= 1.0) return 1.0;
  if (phase < 0.96) return 1.0 - 0.9 * (phase - 0.92) / 0.04;
  return 0.1 + 0.9 * (phase - 0.96) / 0.04;
}

double _tilt_degrees(double phase) {
  if (phase < 0.3) return -9 * _ease(phase / 0.3);
  if (phase < 0.65) return -9 + 16 * _ease((phase - 0.3) / 0.35);
  return 7 - 7 * _ease((phase - 0.65) / 0.35);
}

double _ease(double t) => 0.5 - 0.5 * cos(pi * t);

double _spark_opacity_scale(double phase, bool want_scale) {
  const stops = [0.0, 0.55, 0.65, 0.8, 0.92, 1.0];
  const opacity = [0.0, 0.0, 1.0, 0.9, 0.0, 0.0];
  const scale = [0.3, 0.3, 1.2, 0.85, 1.3, 0.3];
  final values = want_scale ? scale : opacity;
  for (var i = 1; i < stops.length; i++) {
    if (phase <= stops[i]) {
      final span = (phase - stops[i - 1]) / (stops[i] - stops[i - 1]);
      return values[i - 1] + (values[i] - values[i - 1]) * span;
    }
  }
  return values.last;
}

class _ErrorPainter extends CustomPainter {
  _ErrorPainter(this.seconds, {required this.compact}) : super(repaint: seconds);

  final ValueListenable<double> seconds;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final time = seconds.value;
    if (compact) {
      canvas.scale(size.width / 205);
      canvas.translate(-30, -60);
      _paint_bird(canvas, time);
      return;
    }
    canvas.scale(size.width / 240, size.height / 140);
    canvas.translate(0, -30);
    _paint_poles(canvas);
    _paint_cable(canvas, time);
    _paint_spark(canvas, time);
    canvas.save();
    canvas.translate(52, 38);
    canvas.scale(0.5);
    _rotate_about(canvas, 102.5, 123, _tilt_degrees(_phase(time, 3.4)));
    _paint_feet(canvas);
    canvas.translate(-30, -60);
    _paint_bird(canvas, time);
    canvas.restore();
    _paint_rings(canvas);
  }

  void _rotate_about(Canvas canvas, double x, double y, double degrees) {
    canvas.translate(x, y);
    canvas.rotate(degrees * pi / 180);
    canvas.translate(-x, -y);
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  void _paint_poles(Canvas canvas) {
    final paint = Paint()..color = _pole_color;
    for (final left in [8.0, 224.0]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, 44, 8, 126), const Radius.circular(1)), paint);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left - 8, 46, 24, 4), const Radius.circular(2)), paint);
    }
  }

  void _paint_cable(Canvas canvas, double time) {
    final cable = _stroke(hint, 2.5);
    canvas.drawPath(_cable_left, cable);

    canvas.save();
    _rotate_about(canvas, 100, 104, -2.5 * cos(2 * pi * _phase(time, 2.4)));
    canvas.drawPath(_cable_loose, cable);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(134, 119, 9, 11), const Radius.circular(2)),
        Paint()..color = muted);
    canvas.drawPath(_plug_prongs, _stroke(muted, 2));
    canvas.restore();

    canvas.save();
    _rotate_about(canvas, 228, 48, -2.5 * cos(2 * pi * _phase(time, 2.4, 1.2)));
    canvas.drawPath(_cable_hanging, cable);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(164, 117, 12, 13), const Radius.circular(2)),
        Paint()..color = outline_edge);
    final hole = Paint()..color = surface;
    canvas.drawCircle(const Offset(167.5, 121.5), 1.3, hole);
    canvas.drawCircle(const Offset(167.5, 126), 1.3, hole);
    canvas.restore();
  }

  void _paint_spark(Canvas canvas, double time) {
    final phase = _phase(time, 1.6);
    final opacity = _spark_opacity_scale(phase, false);
    if (opacity <= 0) return;
    canvas.save();
    canvas.translate(157.5, 124.5);
    canvas.scale(_spark_opacity_scale(phase, true));
    canvas.drawPath(_spark_cross, _stroke(loss_text.withValues(alpha: opacity), 2));
    canvas.drawCircle(Offset.zero, 2.5, Paint()..color = primary_strong.withValues(alpha: opacity));
    canvas.restore();
  }

  void _paint_feet(Canvas canvas) {
    final feet = _stroke(primary_strong, 5);
    canvas.drawLine(const Offset(80, 124), const Offset(80, 132), feet);
    canvas.drawLine(const Offset(106, 122), const Offset(106, 131), feet);
  }

  void _paint_bird(Canvas canvas, double time) {
    canvas.drawPath(bird_far_wing, Paint()..color = _wing_far);
    canvas.drawPath(bird_beak, Paint()..color = primary_strong);
    final white = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawPath(bird_body, white);

    canvas.save();
    final flap = -24 * _ease(1 - (2 * _phase(time, 0.32) - 1).abs());
    _rotate_about(canvas, 150.5, 150, flap);
    canvas.drawPath(bird_near_wing, white);
    canvas.restore();

    canvas.save();
    canvas.translate(194.5, 138.5);
    canvas.scale(1, _blink_scale(_phase(time, 4)));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -8.5, 9, 17), const Radius.circular(4.5)),
        Paint()..color = primary);
    canvas.restore();
  }

  void _paint_rings(Canvas canvas) {
    final ring = Paint()
      ..color = hint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawOval(const Rect.fromLTWH(86, 100.5, 12, 7), ring);
    canvas.drawOval(const Rect.fromLTWH(100, 101.5, 12, 7), ring);
  }

  @override
  bool shouldRepaint(_ErrorPainter old) => old.compact != compact;
}

class VoltyError extends StatefulWidget {
  const VoltyError({super.key, required this.title, required this.message, this.on_retry, this.compact = false});

  final String title;
  final String message;
  final VoidCallback? on_retry;
  final bool compact;

  @override
  State<VoltyError> createState() => _VoltyErrorState();
}

class _VoltyErrorState extends State<VoltyError> with SingleTickerProviderStateMixin {
  final seconds = ValueNotifier<double>(_static_seconds);
  late final Ticker ticker = createTicker((elapsed) => seconds.value = elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      ticker.stop();
      seconds.value = _static_seconds;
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
    final text = Theme.of(context).textTheme;
    final illustration = ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: widget.compact ? const Size(40, 28) : const Size(240, 140),
          painter: _ErrorPainter(seconds, compact: widget.compact),
        ),
      ),
    );
    final message_style = text.bodyMedium!.copyWith(fontSize: 14, color: muted);

    if (widget.compact) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: loss.withValues(alpha: 0.18),
          border: Border.all(color: loss_edge),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(spacing: 12, children: [
            illustration,
            Expanded(child: Text(widget.message, style: message_style.copyWith(color: ink))),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        illustration,
        const SizedBox(height: 12),
        Text(widget.title,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w500, color: ink)),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(widget.message, textAlign: TextAlign.center, style: message_style),
        ),
        if (widget.on_retry != null) ...[
          const SizedBox(height: 16),
          FilledButton(onPressed: widget.on_retry, child: const Text('Try again')),
        ],
      ]),
    );
  }
}
