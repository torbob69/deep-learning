import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'logo.dart';

const page_size_default = 5;

const _caret_left = IconData(0xe138, fontFamily: 'Phosphor');
const _caret_right = IconData(0xe13a, fontFamily: 'Phosphor');

int page_count(int total, [int page_size = page_size_default]) => total <= 0 ? 1 : (total + page_size - 1) ~/ page_size;

int clamp_page(int total, int page, [int page_size = page_size_default]) => page.clamp(0, page_count(total, page_size) - 1);

List<T> page_items<T>(List<T> items, int page, [int page_size = page_size_default]) {
  final start = clamp_page(items.length, page, page_size) * page_size;
  final end = start + page_size > items.length ? items.length : start + page_size;
  return items.sublist(start, end);
}

/// A list area that keeps the height of a full page, so the pager and what is below it stay put on short pages.
class ReservedRows extends StatelessWidget {
  const ReservedRows({super.key, required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(constraints: BoxConstraints(minHeight: height), child: child);
}

/// Pages are zero-based. Draws nothing when everything fits on one page.
class Pager extends StatelessWidget {
  const Pager({super.key, required this.total, required this.page, this.page_size = page_size_default, this.label_size = 13, required this.on_page});

  final int total;
  final int page;
  final int page_size;
  final double label_size;
  final ValueChanged<int> on_page;

  @override
  Widget build(BuildContext context) {
    if (total <= page_size) return const SizedBox.shrink();
    final last = page_count(total, page_size) - 1;
    final current = clamp_page(total, page, page_size);
    final first_shown = current * page_size + 1;
    final last_shown = (current + 1) * page_size > total ? total : (current + 1) * page_size;
    final label = Theme.of(context).textTheme.bodySmall!.copyWith(color: muted, fontSize: label_size, fontFeatures: tabular);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(child: Text('$first_shown to $last_shown of $total', style: label, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 4),
          _PagerButton(label: 'Previous page', icon: _caret_left, enabled: current > 0, on_tap: () => on_page(current - 1)),
          _PagerButton(label: 'Next page', icon: _caret_right, enabled: current < last, on_tap: () => on_page(current + 1)),
        ],
      ),
    );
  }
}

class _PagerButton extends StatelessWidget {
  const _PagerButton({required this.label, required this.icon, required this.enabled, required this.on_tap});

  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback on_tap;

  @override
  Widget build(BuildContext context) {
    final glyph = SizedBox(
      width: 44,
      height: 44,
      child: Center(child: Icon(icon, size: 20, color: enabled ? ink : muted.withValues(alpha: 0.5))),
    );
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      onTap: enabled ? on_tap : null,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: enabled ? Tappable(on_tap: on_tap, hover: primary_soft, corner: 22, child: glyph) : glyph,
      ),
    );
  }
}
