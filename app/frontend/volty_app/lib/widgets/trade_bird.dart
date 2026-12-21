import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'volty_error.dart';

const bird_width = 54.0;
const bird_height = bird_width * 140 / 205;
const bird_feet = bird_width * 134 / 205;

const wing_far_color = Color(0xFFE9DDFF);

class BirdPose {
  const BirdPose({this.flap_degrees = 0, this.tilt_degrees = 0, this.facing_left = false, this.eye_open = 1.0});

  final double flap_degrees;
  final double tilt_degrees;
  final bool facing_left;
  final double eye_open;
}

double bird_ease(double t) => 0.5 - 0.5 * cos(pi * t);

double wing_flap_degrees(double clock_ms, {double period = 160}) {
  final phase = (clock_ms / period) % 1.0;
  return -26 * bird_ease(1 - (2 * phase - 1).abs());
}

void paint_bird(Canvas canvas, Offset origin, BirdPose pose) {
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.scale(bird_width / 205);
  canvas.translate(102.5, 70);
  if (pose.facing_left) canvas.scale(-1, 1);
  canvas.rotate(pose.tilt_degrees * pi / 180);
  canvas.translate(-132.5, -136);

  final feet = Paint()
    ..color = primary_strong
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(110, 184), const Offset(110, 200), feet);
  canvas.drawLine(const Offset(136, 182), const Offset(136, 200), feet);

  // sayap jauh ikut mengepak, sedikit lebih kecil dan berporos di pangkalnya
  canvas.save();
  canvas.translate(138, 148);
  canvas.rotate(pose.flap_degrees * 0.85 * pi / 180);
  canvas.translate(-138, -148);
  canvas.drawPath(bird_far_wing, Paint()..color = wing_far_color);
  canvas.restore();
  canvas.drawPath(bird_beak, Paint()..color = primary_strong);
  final white = Paint()..color = const Color(0xFFFFFFFF);
  canvas.drawPath(bird_body, white);

  canvas.save();
  canvas.translate(150.5, 150);
  canvas.rotate(pose.flap_degrees * pi / 180);
  canvas.translate(-150.5, -150);
  canvas.drawPath(bird_near_wing, white);
  canvas.restore();

  canvas.save();
  canvas.translate(194.5, 138.5);
  canvas.scale(1, pose.eye_open);
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -8.5, 9, 17), const Radius.circular(4.5)),
      Paint()..color = primary);
  canvas.restore();
  canvas.restore();
}

const step_bar_height = 80.0;
const _bar_pad = 28.0;
const _dot_radius = 6.0;
const _dot_y = 50.0;
const _bird_top = _dot_y - _dot_radius - bird_feet;
const _hop_ms = 550;

double _dot_x(double width, int index, int count) => _bar_pad + index * (width - 2 * _bar_pad) / (count - 1);

/// Penunjuk langkah: burung bertengger di titik langkah sekarang dan melompat ke titik berikutnya.
class TradeStepBar extends StatefulWidget {
  const TradeStepBar({
    super.key,
    required this.labels,
    required this.index,
    this.bird_away = false,
    this.complete = false,
    this.droop = false,
  });

  final List<String> labels;
  final int index;
  final bool bird_away;
  final bool complete;
  final bool droop;

  @override
  State<TradeStepBar> createState() => TradeStepBarState();
}

class TradeStepBarState extends State<TradeStepBar> with SingleTickerProviderStateMixin {
  late final hop = AnimationController(vsync: this, duration: const Duration(milliseconds: _hop_ms), value: 1);
  late int from_index = widget.index;
  var facing_left = false;
  var calm = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    calm = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(TradeStepBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    from_index = oldWidget.index;
    facing_left = widget.index < oldWidget.index;
    if (calm || widget.bird_away || oldWidget.bird_away) {
      from_index = widget.index;
      facing_left = false;
      hop.value = 1;
    } else {
      hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    hop.dispose();
    super.dispose();
  }

  Offset perch_origin(int index, RenderObject ancestor) {
    final box = context.findRenderObject()! as RenderBox;
    final local = Offset(_dot_x(box.size.width, index, widget.labels.length) - bird_width / 2, _bird_top);
    return box.localToGlobal(local, ancestor: ancestor);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.labels[widget.index];
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Step ${widget.index + 1} of ${widget.labels.length}, $name',
      child: SizedBox(
        height: step_bar_height,
        width: double.infinity,
        child: CustomPaint(
          painter: _StepBarPainter(
            hop: hop,
            labels: widget.labels,
            from_index: from_index,
            to_index: widget.index,
            facing_left: facing_left,
            bird_away: widget.bird_away,
            complete: widget.complete,
            droop: widget.droop,
          ),
        ),
      ),
    );
  }
}

class _StepBarPainter extends CustomPainter {
  _StepBarPainter({
    required this.hop,
    required this.labels,
    required this.from_index,
    required this.to_index,
    required this.facing_left,
    required this.bird_away,
    required this.complete,
    required this.droop,
  }) : super(repaint: hop);

  final Animation<double> hop;
  final List<String> labels;
  final int from_index;
  final int to_index;
  final bool facing_left;
  final bool bird_away;
  final bool complete;
  final bool droop;

  @override
  void paint(Canvas canvas, Size size) {
    final count = labels.length;
    final progress = hop.value;
    final moved = const Cubic(0.4, 0.1, 0.3, 1).transform(progress);
    final position = from_index + (to_index - from_index) * moved;
    double x_at(double slot) => _dot_x(size.width, 0, count) + slot * (size.width - 2 * _bar_pad) / (count - 1);

    final line = Paint()
      ..color = border
      ..strokeWidth = 2;
    canvas.drawLine(Offset(x_at(0), _dot_y), Offset(x_at(count - 1.0), _dot_y), line);
    canvas.drawLine(Offset(x_at(0), _dot_y), Offset(x_at(position), _dot_y), line..color = primary_strong);

    for (var k = 0; k < count; k++) {
      final gap = position - k;
      final center = Offset(x_at(k.toDouble()), _dot_y);
      final past = gap > 0.5 || (complete && k == count - 1);
      if (past) {
        canvas.drawCircle(center, _dot_radius, Paint()..color = primary_strong);
      } else {
        canvas.drawCircle(center, _dot_radius, Paint()..color = background);
        canvas.drawCircle(
          center,
          _dot_radius - 1,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = gap < -0.5 ? outline_edge : primary_strong,
        );
      }
      final label = TextPainter(
        text: TextSpan(
          text: labels[k],
          style: TextStyle(fontFamily: font_family, fontSize: 12, color: k == to_index ? ink : hint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(center.dx - label.width / 2, 62));
    }

    if (bird_away) return;
    final lift = 26 * sin(pi * progress);
    final pose = BirdPose(
      flap_degrees: wing_flap_degrees(progress * _hop_ms, period: _hop_ms / 4),
      tilt_degrees: droop ? 15 : 0,
      facing_left: facing_left,
      eye_open: droop ? 0.4 : 1,
    );
    paint_bird(canvas, Offset(x_at(position) - bird_width / 2, _bird_top - lift + (droop ? 3 : 0)), pose);
  }

  @override
  bool shouldRepaint(_StepBarPainter old) =>
      old.from_index != from_index ||
      old.to_index != to_index ||
      old.facing_left != facing_left ||
      old.bird_away != bird_away ||
      old.complete != complete ||
      old.droop != droop ||
      old.labels != labels;
}
