import 'package:material_ui/material_ui.dart';

class Office3d extends StatelessWidget {
  const Office3d({super.key, required this.running, required this.progress, this.result, this.on_ready});

  final bool running;
  final int progress;
  final Map<String, dynamic>? result;
  final VoidCallback? on_ready;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
