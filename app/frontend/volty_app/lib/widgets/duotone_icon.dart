import 'package:material_ui/material_ui.dart';

import '../theme.dart';

enum DuotoneKind { user, sign_out, trash, info }

const _lilac_fill = Color(0x9ECDB9F5);

/// Ikon dua nada untuk judul kelompok di Settings: garis ungu, isi lilac lembut; versi bahaya merah.
class DuotoneIcon extends StatelessWidget {
  const DuotoneIcon(this.kind, {super.key, this.danger = false, this.size = 24});

  final DuotoneKind kind;
  final bool danger;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _DuotonePainter(
          kind,
          stroke: danger ? loss_text : primary_strong,
          fill: danger ? loss.withValues(alpha: 0.55) : _lilac_fill,
        ),
      ),
    );
  }
}

class _DuotonePainter extends CustomPainter {
  _DuotonePainter(this.kind, {required this.stroke, required this.fill});

  final DuotoneKind kind;
  final Color stroke;
  final Color fill;

  Path _line(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final fill_paint = Paint()..color = fill;
    final line_paint = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void shape(Path path) {
      canvas.drawPath(path, fill_paint);
      canvas.drawPath(path, line_paint);
    }

    switch (kind) {
      case DuotoneKind.user:
        shape(Path()..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4)));
        shape(Path()
          ..moveTo(4.5, 20.5)
          ..cubicTo(5.1, 16.5, 8.1, 14.5, 12, 14.5)
          ..cubicTo(15.9, 14.5, 18.9, 16.5, 19.5, 20.5)
          ..close());
      case DuotoneKind.sign_out:
        shape(Path()
          ..moveTo(12, 4)
          ..lineTo(6, 4)
          ..arcToPoint(const Offset(4, 6), radius: const Radius.circular(2), clockwise: false)
          ..lineTo(4, 18)
          ..arcToPoint(const Offset(6, 20), radius: const Radius.circular(2), clockwise: false)
          ..lineTo(12, 20)
          ..close());
        canvas.drawPath(_line(const [Offset(15.5, 8), Offset(19.5, 12), Offset(15.5, 16)]), line_paint);
        canvas.drawPath(_line(const [Offset(19.5, 12), Offset(10, 12)]), line_paint);
      case DuotoneKind.trash:
        shape(Path()
          ..moveTo(6, 8)
          ..lineTo(18, 8)
          ..lineTo(17.1, 19)
          ..arcToPoint(const Offset(15.1, 20.8), radius: const Radius.circular(2))
          ..lineTo(8.9, 20.8)
          ..arcToPoint(const Offset(6.9, 19), radius: const Radius.circular(2))
          ..close());
        canvas.drawPath(_line(const [Offset(4, 7), Offset(20, 7)]), line_paint);
        canvas.drawPath(
          Path()
            ..moveTo(9, 7)
            ..lineTo(9, 5)
            ..arcToPoint(const Offset(10, 4), radius: const Radius.circular(1))
            ..lineTo(14, 4)
            ..arcToPoint(const Offset(15, 5), radius: const Radius.circular(1))
            ..lineTo(15, 7),
          line_paint,
        );
      case DuotoneKind.info:
        shape(Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.5)));
        canvas.drawPath(_line(const [Offset(12, 11), Offset(12, 16)]), line_paint);
        canvas.drawPath(_line(const [Offset(12, 8), Offset(12, 8.01)]), line_paint);
    }
  }

  @override
  bool shouldRepaint(_DuotonePainter old) => old.kind != kind || old.stroke != stroke || old.fill != fill;
}
