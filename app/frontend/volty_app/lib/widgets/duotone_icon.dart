import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'solar_icon.dart';

enum DuotoneKind { user, sign_out, trash, info }

const _solar_names = {
  DuotoneKind.user: 'user',
  DuotoneKind.sign_out: 'logout-2',
  DuotoneKind.trash: 'trash-bin-trash',
  DuotoneKind.info: 'info-circle',
};

/// Ikon judul kelompok di Settings: ikon Solar dua nada, ungu; versi bahaya merah.
class DuotoneIcon extends StatelessWidget {
  const DuotoneIcon(this.kind, {super.key, this.danger = false, this.size = 24});

  final DuotoneKind kind;
  final bool danger;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SolarIcon(_solar_names[kind]!, size: size, color: danger ? loss_text : primary_strong);
  }
}
