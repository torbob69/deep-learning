import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ikon di sidebar (assets/fonts/Phosphor.ttf), urutannya sama dengan `destinations`.
const destination_icons = [
  IconData(0xe2c2, fontFamily: 'Phosphor'), // house
  IconData(0xe344, fontFamily: 'Phosphor'), // newspaper
  IconData(0xe156, fontFamily: 'Phosphor'), // chart-line-up
  IconData(0xe15a, fontFamily: 'Phosphor'), // chart-pie-slice
  IconData(0xed62, fontFamily: 'Phosphor'), // ranking
  IconData(0xe46a, fontFamily: 'Phosphor'), // star
  IconData(0xe39c, fontFamily: 'Phosphor'), // path
  IconData(0xe238, fontFamily: 'Phosphor'), // file-magnifying-glass
  IconData(0xe0e6, fontFamily: 'Phosphor'), // book-open
];

/// Logo aplikasi tanpa nama: path dari app/brand/volty-mark.svg, diwarnai ungu aplikasi.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 256);
    final tile = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 256, 256), const Radius.circular(58));
    canvas.drawRRect(tile, Paint()..color = primary);
    canvas.clipRRect(tile);
    canvas.translate(-11, -16);
    canvas.scale(1.1);

    final back_fin = Path()
      ..moveTo(120, 150)
      ..cubicTo(110, 118, 116, 88, 134, 66)
      ..cubicTo(138, 96, 146, 124, 156, 146)
      ..close();
    canvas.drawPath(back_fin, Paint()..color = const Color(0xFFE9DDFF));

    final beak = Path()
      ..moveTo(206, 136)
      ..cubicTo(218, 135, 228, 140, 229, 146)
      ..cubicTo(229, 152, 218, 155, 206, 152)
      ..close();
    canvas.drawPath(beak, Paint()..color = primary_strong);

    final body = Path()
      ..moveTo(64, 168)
      ..cubicTo(86, 150, 120, 142, 150, 146)
      ..cubicTo(162, 128, 184, 120, 202, 128)
      ..cubicTo(214, 134, 216, 148, 208, 156)
      ..cubicTo(198, 166, 182, 170, 168, 172)
      ..cubicTo(140, 190, 104, 194, 72, 186)
      ..cubicTo(60, 194, 48, 196, 36, 196)
      ..cubicTo(46, 188, 54, 178, 64, 168)
      ..close();
    final front_fin = Path()
      ..moveTo(140, 150)
      ..cubicTo(150, 112, 176, 86, 210, 74)
      ..cubicTo(200, 110, 182, 136, 166, 154)
      ..close();
    final tip = Path()
      ..moveTo(184, 126)
      ..cubicTo(186, 113, 194, 105, 205, 102)
      ..cubicTo(201, 110, 199, 118, 199, 125)
      ..close();
    final white = Paint()..color = Colors.white;
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round;
    for (final path in [body, front_fin]) {
      canvas.drawPath(path, white);
      canvas.drawPath(path, outline);
    }
    canvas.drawPath(tip, white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(190, 130, 9, 17), const Radius.circular(4.5)), Paint()..color = primary);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}
