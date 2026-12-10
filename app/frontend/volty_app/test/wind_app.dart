import 'package:material_ui/material_ui.dart';
import 'package:volty_app/theme.dart';
import 'package:wind_kit/wind_kit.dart';

Widget wind_app({ThemeData? theme, required Widget home}) {
  return WindTheme(data: volty_wind_theme(), builder: (context, controller) => MaterialApp(theme: theme, home: home));
}
