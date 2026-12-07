import 'package:material_ui/material_ui.dart';

class Office3d extends StatelessWidget {
  const Office3d(
      {super.key,
      required this.running,
      required this.progress,
      this.result,
      this.error,
      this.with_form = false,
      this.draft,
      this.market,
      this.on_ready,
      this.on_failed,
      this.on_draft,
      this.on_run});

  final bool running;
  final int progress;
  final Map<String, dynamic>? result;
  final String? error;
  final bool with_form;
  final Map<String, dynamic> Function()? draft;
  final String? market;
  final VoidCallback? on_ready;
  final VoidCallback? on_failed;
  final void Function(String json)? on_draft;
  final VoidCallback? on_run;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
