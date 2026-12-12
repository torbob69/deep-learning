import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'trade_bird.dart';

enum DeliveryOutcome { delivered, rejected }

const _string_color = Color(0xFFC9B3F2);
const _lid_color = Color(0xFFD6C6F3);

const _lead_steps = [('pick', 300.0), ('lift', 1300.0), ('fly1', 350.0), ('fly2', 350.0)];
const _lead_ms = 2300.0;
const _calm_hold_ms = 400.0;
const _calm_fade_ms = 250.0;
const _closed_note = 'Fills at the next open, 09:30 New York.';

class DeliveryPhase {
  const DeliveryPhase(this.name, this.start, this.duration);

  final String name;
  final double start;
  final double duration;

  double get end => start + duration;
}

/// Satu-satunya pengatur waktu pengiriman: satu Ticker, waktu urutan [time] (ms) berjalan lewat fase
/// pick, lift, fly1, fly2 (menunggu respons di sini), lalu ekor sesuai hasil. Permintaan jaringan tidak pernah
/// menunggu animasi; animasi yang menunggu respons.
class DeliveryController extends ChangeNotifier {
  DeliveryController({
    required TickerProvider vsync,
    required this.calm,
    required this.closed,
    required this.tag,
    required this.buying,
    required this.stage_size,
    required this.perch_review,
    required this.perch_done,
    required this.on_finish,
  }) {
    var start = 0.0;
    for (final step in _lead_steps) {
      phases.add(DeliveryPhase(step.$1, start, step.$2));
      start += step.$2;
    }
    ticker = vsync.createTicker(on_tick)..start();
  }

  final bool calm;
  final bool closed;
  final String tag;
  final bool buying;
  final Size stage_size;
  final Offset perch_review;
  final Offset perch_done;
  final VoidCallback on_finish;

  late final Ticker ticker;
  final phases = <DeliveryPhase>[];
  var last_elapsed = Duration.zero;
  var time = 0.0;
  var clock = 0.0;
  var applied = false;
  var finished = false;
  var skip_requested = false;
  var applied_at = 0.0;
  DeliveryOutcome? outcome;
  String? detail;
  var lands_on_done = false;
  VoidCallback? apply;

  bool get rejected => outcome == DeliveryOutcome.rejected;

  Offset get perch_end => lands_on_done ? perch_done : perch_review;

  double? start_of(String name) {
    for (final phase in phases) {
      if (phase.name == name) return phase.start;
    }
    return null;
  }

  bool reached(String name) {
    final start = start_of(name);
    return start != null && time >= start;
  }

  double elapsed_in(String name) => time - (start_of(name) ?? time);

  double get end_time => phases.last.end;

  List<(String, double)> tail_steps() {
    final ok = outcome == DeliveryOutcome.delivered;
    if (closed) {
      if (ok) return [('set', 200), ('land', 350), ('moon', 600), ('ret1', 350), ('ret2', 350)];
      return [('set', 200), ('land', 350), ('stamp', 450), ('take', 350), ('ret1', 350), ('ret2', 350)];
    }
    if (ok) return [('hang', 350), ('knock', 550), ('open', 600), ('ret1', 300), ('ret2', 300)];
    return [('hang', 300), ('stamp', 450), ('take', 350), ('ret1', 350), ('ret2', 350)];
  }

  void arrive(DeliveryOutcome result, {required bool to_done, String? message, required VoidCallback show}) {
    if (finished || outcome != null) return;
    outcome = result;
    detail = message;
    lands_on_done = to_done;
    apply = show;
    if (!calm) {
      var start = phases.last.end;
      for (final step in tail_steps()) {
        phases.add(DeliveryPhase(step.$1, start, step.$2));
        start += step.$2;
      }
    }
  }

  void skip() => skip_requested = true;

  void on_tick(Duration elapsed) {
    final dt = (elapsed - last_elapsed).inMicroseconds / 1000;
    last_elapsed = elapsed;
    clock += dt;
    if (calm) {
      tick_calm(dt);
    } else {
      tick_flight(dt);
    }
    notifyListeners();
  }

  void tick_calm(double dt) {
    time += dt;
    if (outcome != null && !applied && time >= _calm_hold_ms) {
      applied_at = time;
      show_result();
    }
    if (applied && time >= applied_at + _calm_fade_ms) finish();
  }

  void tick_flight(double dt) {
    if (skip_requested && outcome != null) {
      time = end_time;
    } else {
      time += dt;
      if (outcome == null && time > _lead_ms) time = _lead_ms;
    }
    final apply_at = start_of('ret1');
    if (outcome != null && !applied && apply_at != null && time >= apply_at) show_result();
    if (outcome != null && time >= end_time) finish();
  }

  void show_result() {
    applied = true;
    apply?.call();
  }

  void finish() {
    if (finished) return;
    finished = true;
    ticker.stop();
    on_finish();
  }

  double form_opacity(double low) {
    if (finished) return 1;
    if (calm) return applied ? ((time - applied_at) / _calm_fade_ms).clamp(0.0, 1.0) : 1.0;
    final apply_at = start_of('ret1');
    if (apply_at != null && time >= apply_at) return low + (1 - low) * ((time - apply_at) / 500).clamp(0.0, 1.0);
    return 1 - (1 - low) * ((time - 300) / 1200).clamp(0.0, 1.0);
  }

  double get scene_opacity {
    final apply_at = start_of('ret1');
    if (apply_at == null || time < apply_at) return 1;
    return 1 - ((time - apply_at) / 400).clamp(0.0, 1.0);
  }

  String? get note_label {
    if (calm || outcome == null) return null;
    if (rejected) return reached('stamp') ? 'Order not accepted' : null;
    if (closed) return reached('moon') ? _closed_note : null;
    return reached('open') ? 'Delivered' : null;
  }

  double get note_opacity {
    final start = start_of(rejected ? 'stamp' : (closed ? 'moon' : 'open'));
    if (start == null) return 0;
    return ((time - start) / 300).clamp(0.0, 1.0) * scene_opacity;
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }
}

/// Meredupkan isi formulir selama pengiriman dan memunculkannya lagi saat hasil tampil.
class DeliveryDim extends StatelessWidget {
  const DeliveryDim({super.key, required this.controller, required this.low, required this.child});

  final DeliveryController? controller;
  final double low;
  final Widget child;

  static final _idle = ValueNotifier<int>(0);

  @override
  Widget build(BuildContext context) {
    final run = controller;
    return AnimatedBuilder(
      animation: run ?? _idle,
      builder: (context, child) => Opacity(opacity: run?.form_opacity(low) ?? 1, child: child),
      child: child,
    );
  }
}

class DeliveryScene extends StatelessWidget {
  const DeliveryScene({super.key, required this.controller});

  final DeliveryController controller;

  @override
  Widget build(BuildContext context) {
    final layout = _Layout(controller);
    final detail = controller.detail;
    return GestureDetector(
      key: const ValueKey('delivery-scene'),
      behavior: HitTestBehavior.opaque,
      onTap: controller.skip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(painter: _ScenePainter(controller, layout)),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: layout.pad_top + 16,
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final label = controller.note_label;
                if (label == null) return const SizedBox.shrink();
                final text = Theme.of(context).textTheme.bodyMedium!;
                return Opacity(
                  opacity: controller.note_opacity,
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label,
                            textAlign: TextAlign.center,
                            style: text.copyWith(fontSize: 13, color: controller.rejected ? loss_text : muted)),
                        if (controller.rejected && detail != null)
                          Text(detail, textAlign: TextAlign.center, style: text.copyWith(fontSize: 12.5, color: muted)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            right: 14,
            bottom: 8,
            child: ExcludeSemantics(
              child: Text('Tap to skip', style: TextStyle(fontFamily: font_family, fontSize: 11.5, color: muted)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Layout {
  _Layout(DeliveryController run)
      : mid_x = run.stage_size.width / 2,
        pad_top = run.stage_size.height / 2 + 36,
        closed = run.closed;

  final double mid_x;
  final double pad_top;
  final bool closed;

  double get door_x => mid_x - 28;
  double get door_y => pad_top - 92;
  Offset get parcel => closed ? Offset(mid_x - 20, pad_top - 30) : Offset(mid_x, pad_top - 34);
  Offset get hover => closed ? Offset(parcel.dx - 7, parcel.dy - 58) : Offset(parcel.dx - 7, parcel.dy - 22);
  Offset get knock => Offset(mid_x + 36, parcel.dy - 46);
  Offset get land => Offset(mid_x + 30, pad_top - bird_feet);
  Offset get rest => closed ? land : knock;
}

class _Leg {
  const _Leg(this.name, this.from, this.to, this.curve_x, this.curve_y);

  final String name;
  final Offset from;
  final Offset to;
  final Curve curve_x;
  final Curve curve_y;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.run, this.layout) : super(repaint: run) {
    final on_ribbon = run.buying ? on_gain : on_loss;
    tag_text = TextPainter(
      text: TextSpan(
        text: run.tag,
        style: TextStyle(fontFamily: font_family, fontSize: 8.5, fontWeight: FontWeight.w600, color: on_ribbon),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  final DeliveryController run;
  final _Layout layout;
  late final TextPainter tag_text;

  static const _ease_in = Curves.easeIn;
  static const _ease_out = Curves.easeOut;
  static const _both = Curves.easeInOut;
  static const _lift_curve = Cubic(0.25, 0.7, 0.3, 1);
  static const _flat = Curves.linear;

  Color get ribbon => run.buying ? gain : loss;

  List<_Leg> legs() {
    final start = run.perch_review;
    final lifted = start + const Offset(0, -46);
    final hover = layout.hover;
    final apex = Offset((start.dx + hover.dx) / 2, min(lifted.dy, hover.dy) - 28);
    final rest = layout.rest;
    final end = run.perch_end;
    final back_apex = Offset((rest.dx + end.dx) / 2, min(rest.dy, start.dy) - 40);
    final result = [
      _Leg('lift', start, lifted, _flat, _lift_curve),
      _Leg('fly1', lifted, apex, _ease_in, _ease_out),
      _Leg('fly2', apex, hover, _ease_out, _ease_in),
    ];
    if (layout.closed) {
      result.add(_Leg('land', hover, rest, _both, _ease_in));
    } else {
      result.add(_Leg('hang', hover, rest, _both, _both));
    }
    result.add(_Leg('ret1', rest, back_apex, _ease_in, _ease_out));
    result.add(_Leg('ret2', back_apex, end, _ease_out, _ease_in));
    return result;
  }

  Offset courier_origin() {
    var position = run.perch_review;
    for (final leg in legs()) {
      final start = run.start_of(leg.name);
      if (start == null || run.time < start) continue;
      var duration = 0.0;
      for (final phase in run.phases) {
        if (phase.name == leg.name) duration = phase.duration;
      }
      final progress = ((run.time - start) / duration).clamp(0.0, 1.0);
      position = Offset(
        leg.from.dx + (leg.to.dx - leg.from.dx) * leg.curve_x.transform(progress),
        leg.from.dy + (leg.to.dy - leg.from.dy) * leg.curve_y.transform(progress),
      );
    }
    if (run.start_of('knock') != null && run.reached('knock') && run.elapsed_in('knock') < 550) {
      final u = run.elapsed_in('knock') / 550;
      if (u < 0.48) position += Offset(-10 * sin(pi * ((u % 0.24) / 0.24)), 0);
    }
    return position;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fade = run.scene_opacity;
    if (fade > 0 && run.time >= 300) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
      paint_pad_and_door(canvas);
      paint_parcel(canvas);
      paint_knock_marks(canvas);
      paint_tick_and_sparks(canvas);
      canvas.restore();
    }
    paint_courier(canvas);
  }

  void paint_pad_and_door(Canvas canvas) {
    final appear = ((run.time - 300) / 600).clamp(0.0, 1.0);
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, appear));
    final pad = RRect.fromRectAndRadius(Rect.fromLTWH(layout.mid_x - 75, layout.pad_top, 150, 10), const Radius.circular(5));
    canvas.drawRRect(pad, Paint()..color = surface_violet);
    canvas.drawLine(
      Offset(layout.mid_x - 71, layout.pad_top + 1),
      Offset(layout.mid_x + 71, layout.pad_top + 1),
      Paint()
        ..color = outline_edge
        ..strokeWidth = 2,
    );

    final room = Rect.fromLTWH(layout.door_x, layout.door_y, 56, 92);
    final room_shape = RRect.fromRectAndCorners(room, topLeft: const Radius.circular(4), topRight: const Radius.circular(4));
    canvas.drawRRect(room_shape, Paint()..color = background);
    final open = run.start_of('open');
    var swing = 0.0;
    if (open != null && run.time >= open) {
      final glow = ((run.time - open) / 500).clamp(0.0, 1.0);
      canvas.save();
      canvas.clipRRect(room_shape);
      canvas.saveLayer(room, Paint()..color = Color.fromRGBO(0, 0, 0, glow));
      canvas.drawRect(
        room,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, 0.1),
            radius: 1.02,
            colors: [wing_far_color, primary_strong, primary_strong],
            stops: [0, 0.75, 1],
          ).createShader(room),
      );
      canvas.restore();
      canvas.restore();
      swing = bird_ease(((run.time - open) / 550).clamp(0.0, 1.0));
    }
    stroke_rrect(canvas, room_shape.deflate(1.5), outline_edge, 3);

    final leaf_width = 56 * cos(swing * 70 * pi / 180);
    final leaf = RRect.fromRectAndCorners(
      Rect.fromLTWH(layout.door_x, layout.door_y, leaf_width, 92),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
    );
    canvas.drawRRect(leaf, Paint()..color = surface_violet);
    if (leaf_width > 20) stroke_rrect(canvas, leaf.deflate(5.5), border, 5);
    stroke_rrect(canvas, leaf.deflate(1.5), outline_edge, 3);
    canvas.drawCircle(Offset(layout.door_x + leaf_width - 11.5, layout.door_y + 50.5), 3.5, Paint()..color = _string_color);
    paint_moon(canvas, leaf_width);
    canvas.restore();
  }

  void stroke_rrect(Canvas canvas, RRect shape, Color color, double width) {
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  void paint_moon(Canvas canvas, double leaf_width) {
    final start = run.start_of('moon');
    if (start == null || run.time < start || leaf_width < 40) return;
    final glow = ((run.time - start) / 400).clamp(0.0, 1.0);
    final center = Offset(layout.door_x + 22, layout.door_y + 23);
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = primary_strong.withValues(alpha: 0.6 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: 8)),
      Path()..addOval(Rect.fromCircle(center: center + const Offset(4, -3.5), radius: 7)),
    );
    canvas.drawPath(moon, Paint()..color = wing_far_color.withValues(alpha: 0.7 + 0.3 * glow));
  }

  void paint_parcel(Canvas canvas) {
    final start_name = layout.closed ? 'set' : 'hang';
    final start = run.start_of(start_name);
    if (start == null || run.time < start) return;
    final take = run.start_of('take');
    if (take != null && run.time >= take) return;
    final open = run.start_of('open');
    var scale = 1.0;
    if (open != null && run.time >= open) {
      final gone = ((run.time - open) / 250).clamp(0.0, 1.0);
      if (gone >= 1) return;
      scale = 1 - 0.5 * gone;
    }

    final spot = layout.parcel;
    var origin = spot;
    var angle = 0.0;
    if (layout.closed) {
      final fall = Curves.easeIn.transform(((run.time - start) / 200).clamp(0.0, 1.0));
      origin = Offset(spot.dx, spot.dy - 36 * (1 - fall));
    } else {
      final u = ((run.time - start) / 900).clamp(0.0, 1.0);
      if (u < 0.4) {
        origin += Offset(0, -8 * (1 - u / 0.4));
        angle = 9 * (u / 0.4);
      } else if (u < 0.7) {
        angle = 9 - 14 * ((u - 0.4) / 0.3);
      } else {
        angle = -5 * (1 - (u - 0.7) / 0.3);
      }
    }

    final stamp = run.start_of('stamp');
    var shake = 0.0;
    var stamp_progress = 0.0;
    if (stamp != null && run.time >= stamp) {
      final u = ((run.time - stamp) / 450).clamp(0.0, 1.0);
      shake = -4 * sin(u * 2.5 * pi) * (1 - u);
      stamp_progress = ((run.time - stamp) / 180).clamp(0.0, 1.0);
    }

    canvas.save();
    canvas.translate(origin.dx + shake + 20, origin.dy - (layout.closed ? 0 : 8));
    canvas.rotate(angle * pi / 180);
    canvas.scale(scale);
    canvas.translate(-20, layout.closed ? 0 : 8);
    if (!layout.closed) {
      canvas.drawRect(const Rect.fromLTWH(19, -8, 2, 8), Paint()..color = _string_color);
    }
    paint_parcel_box(canvas, stamp_progress);
    canvas.restore();
  }

  void paint_parcel_box(Canvas canvas, double stamp_progress) {
    canvas.drawRRect(
      RRect.fromRectAndCorners(const Rect.fromLTWH(0, 7, 40, 23),
          bottomLeft: const Radius.circular(4), bottomRight: const Radius.circular(4)),
      Paint()..color = wing_far_color,
    );
    canvas.drawRect(Rect.fromLTWH(17, 7, 6, 23), Paint()..color = ribbon);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-2, 0, 44, 9), const Radius.circular(3)), Paint()..color = _lid_color);
    canvas.drawRect(Rect.fromLTWH(19, 0, 6, 9), Paint()..color = ribbon);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3, 14, 34, 12), const Radius.circular(3)), Paint()..color = ribbon);
    canvas.save();
    final fit = min(1.0, 32 / tag_text.width);
    canvas.translate(20, 20);
    canvas.scale(fit);
    tag_text.paint(canvas, Offset(-tag_text.width / 2, -tag_text.height / 2));
    canvas.restore();

    if (stamp_progress <= 0) return;
    final pop = const Cubic(0.3, 1.5, 0.5, 1).transform(stamp_progress);
    canvas.save();
    canvas.translate(39, 0);
    canvas.rotate((-20 + 8 * pop) * pi / 180);
    canvas.scale(2.2 - 1.2 * pop);
    canvas.drawCircle(Offset.zero, 10, Paint()..color = loss);
    canvas.drawCircle(
      Offset.zero,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = loss_text,
    );
    final cross = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = on_loss;
    canvas.drawLine(const Offset(-3.5, -3.5), const Offset(3.5, 3.5), cross);
    canvas.drawLine(const Offset(-3.5, 3.5), const Offset(3.5, -3.5), cross);
    canvas.restore();
  }

  void paint_knock_marks(Canvas canvas) {
    final start = run.start_of('knock');
    if (start == null || run.time < start || run.time > start + 550) return;
    final u = (run.time - start) / 550;
    if (u >= 0.48) return;
    final flash = 1 - ((u % 0.24) / 0.24 * 2 - 1).abs();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = primary_strong.withValues(alpha: flash);
    final x = layout.door_x + 60;
    final y = layout.door_y + 18;
    canvas.drawArc(Rect.fromLTWH(x - 3.5, y, 7, 14), -pi / 2, pi, false, paint);
    canvas.drawArc(Rect.fromLTWH(x + 3.5, y - 3, 7, 20), -pi / 2, pi, false, paint);
  }

  void paint_tick_and_sparks(Canvas canvas) {
    final open = run.start_of('open');
    if (open == null || run.time < open || run.closed || run.rejected) return;
    final t = run.time - open;
    final center = Offset(layout.door_x + 28, layout.door_y + 45);
    final pop = const Cubic(0.3, 1.6, 0.5, 1).transform((t / 350).clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(0.3 + 0.7 * pop);
    canvas.drawCircle(Offset.zero, 17, Paint()..color = primary);
    canvas.drawCircle(
      Offset.zero,
      16,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = primary_strong,
    );
    final check = Path()
      ..moveTo(-5.25, 0.4)
      ..lineTo(-1.9, 3.75)
      ..lineTo(5.25, -3.4);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFFFFF),
    );
    canvas.restore();

    final spark_colors = [primary_strong, wing_far_color, const Color(0xFFFFFFFF), primary];
    final u = (t / 900).clamp(0.0, 1.0);
    for (var i = 0; i < 8; i++) {
      final angle = i / 8 * 2 * pi;
      final reach = 24.0 + (i % 2) * 12;
      final spot = center + Offset(cos(angle), sin(angle)) * (reach * Curves.easeOut.transform(u));
      canvas.drawCircle(spot, 2.5, Paint()..color = spark_colors[i % 4].withValues(alpha: 1 - u));
    }
  }

  void paint_courier(Canvas canvas) {
    final origin = courier_origin() + Offset(0, flutter_offset());
    final still = run.closed && run.reached('land') && !run.reached('ret1');
    var tilt = 0.0;
    var eye = 1.0;
    if (run.reached('stamp')) {
      tilt = 14;
      eye = 0.4;
    }
    if (run.reached('knock') && !run.reached('ret1') && run.elapsed_in('knock') < 1150) {
      tilt = nod_degrees(run.elapsed_in('knock') / 600 % 1.0);
    }
    final facing_left = run.reached('fly1') && !run.reached('ret1') && !run.reached('stamp');
    final pose = BirdPose(
      flap_degrees: still ? 0 : wing_flap_degrees(run.clock),
      tilt_degrees: tilt,
      facing_left: facing_left || (run.reached('stamp') && !run.reached('ret1')),
      eye_open: eye,
    );
    paint_bird(canvas, origin, pose);

    final hide = run.start_of(layout.closed ? 'set' : 'hang');
    final take = run.start_of('take');
    final taken = take != null && run.time >= take;
    final held = taken || hide == null || run.time < hide;
    if (!held) return;
    final grow = taken ? 1.0 : Curves.easeOut.transform((run.time / 250).clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(origin.dx + 7 + 20, origin.dy + 22);
    canvas.scale(0.3 + 0.7 * grow);
    canvas.translate(-20, 0);
    paint_parcel_box(canvas, 0);
    canvas.restore();
  }

  double flutter_offset() {
    if (run.closed && run.reached('land') && !run.reached('ret1')) return 0;
    return -1.5 * (1 - cos(2 * pi * run.clock / 220));
  }

  double nod_degrees(double u) {
    if (u >= 0.48) return 0;
    return 13 * sin(pi * ((u % 0.24) / 0.24));
  }

  @override
  bool shouldRepaint(_ScenePainter old) => true;
}
