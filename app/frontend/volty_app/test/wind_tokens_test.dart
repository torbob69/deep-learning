import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/theme.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  testWidgets('token Wind menghasilkan warna dan radius tema', (tester) async {
    await tester.pumpWidget(WindTheme(
      data: volty_wind_theme(),
      builder: (context, controller) => MaterialApp(
        home: WDiv(className: 'w-20 h-20 bg-surface rounded-panel border border-line', child: const WText('x', className: 'text-ink text-meta')),
      ),
    ));
    final box = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).map((e) => e.decoration).whereType<BoxDecoration>().firstWhere((d) => d.color == surface);
    expect(box.borderRadius, BorderRadius.circular(panel_radius));
  });
}
