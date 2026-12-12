import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class LabelValue extends StatelessWidget {
  const LabelValue(this.rows, {super.key, this.value_color = ink, this.size = size_meta});

  final List<(String, String)> rows;
  final Color value_color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final label_style = display_style(size, weight: FontWeight.w400, color: muted);
    final value_style = display_style(size, weight: FontWeight.w400, color: value_color);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(row.$1, style: label_style),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(row.$2, maxLines: 1, style: value_style),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
