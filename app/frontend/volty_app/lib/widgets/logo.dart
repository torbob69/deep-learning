import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// Logo yang aslinya putih, butuh alas gelap
const _white_logos = {'AAPL', 'AMZN', 'BA', 'CAT', 'DIS', 'INTC', 'LMT', 'NKE', 'UNH', 'V'};

/// Logo emiten (assets/logos). Kalau file tidak ada, huruf ticker dengan warna sektor.
class StockLogo extends StatelessWidget {
  const StockLogo(this.ticker, {super.key, this.size = 44});

  final String ticker;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        // ruang lebih lega supaya sudut logo tidak terpotong lingkaran
        padding: EdgeInsets.all(size * 0.2),
        decoration: BoxDecoration(
          color: _white_logos.contains(ticker) ? const Color(0xFF14121C) : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: border),
        ),
        child: Image.asset(
          'assets/logos/$ticker.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => FittedBox(child: Text(ticker, style: display_style(size_title, color: primary))),
        ),
      ),
    );
  }
}

/// Area yang bisa diketuk dengan latar hover dan cincin fokus yang jelas.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.child,
    required this.on_tap,
    this.color = Colors.transparent,
    this.hover = surface_violet,
    this.selected,
    this.corner = radius,
  });

  final Widget child;
  final VoidCallback on_tap;
  final Color color;
  final Color hover;
  final bool? selected;
  final double corner;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  var focused = false;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(widget.corner);
    return Semantics(
      button: true,
      selected: widget.selected,
      child: Container(
        foregroundDecoration:
            focused ? BoxDecoration(borderRadius: corners, border: Border.all(color: primary_strong, width: 2)) : null,
        child: Material(
          color: widget.color,
          borderRadius: corners,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.on_tap,
            hoverColor: widget.hover,
            onFocusChange: (value) => setState(() => focused = value),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

