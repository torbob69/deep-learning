import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volty_app/data/api.dart';
import 'package:volty_app/theme.dart';
import 'package:volty_app/widgets/common.dart';
import 'package:volty_app/widgets/volty_error.dart';

Widget host(Widget child, {bool disable_animations = false}) => MaterialApp(
      theme: volty_theme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disable_animations),
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('shows title and message and fires retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(host(VoltyError(title: 'Connection lost', message: 'A bird got tangled in the cable.', on_retry: () => retries++)));
    expect(find.text('Connection lost'), findsOneWidget);
    expect(find.text('A bird got tangled in the cable.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('does not tick when animations are disabled', (tester) async {
    await tester.pumpWidget(host(const VoltyError(title: 'Oops', message: 'x'), disable_animations: true));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('ticks otherwise and stops after dispose', (tester) async {
    await tester.pumpWidget(host(const VoltyError(title: 'Oops', message: 'x')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(host(const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('ErrorBox maps network and other errors', (tester) async {
    await tester.pumpWidget(host(ErrorBox(ApiError('No connection. Try again.'), on_retry: () {})));
    expect(find.text('Connection lost'), findsOneWidget);
    expect(find.text('A bird got tangled in the cable.'), findsOneWidget);

    await tester.pumpWidget(host(ErrorBox(Exception('boom'), on_retry: () {})));
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('boom'), findsOneWidget);
  });
}
