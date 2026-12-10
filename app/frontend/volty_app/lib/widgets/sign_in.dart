import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/auth.dart';
import 'common.dart';
import 'google_button.dart';

const kept_existing_notice = 'You already had a portfolio; this device’s practice portfolio was not merged.';
const _failed = 'Google sign-in didn’t go through. Please try again.';

/// Halaman masuk yang minimal: judul, satu kalimat, tombol Google.
class SignInPanel extends StatelessWidget {
  const SignInPanel({super.key, required this.title, this.on_signed_in});

  final String title;
  final VoidCallback? on_signed_in;

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'pt-10 flex flex-col items-start gap-3 axis-max',
      children: [
        PageTitle(title),
        const WText(
          'Practice with virtual money. Your current practice portfolio moves to your account.',
          className: 'font-sans text-body text-muted',
        ),
        WDiv(className: 'h-5'),
        GoogleSignInButton(on_signed_in: on_signed_in),
      ],
    );
  }
}

/// Tombol Google. Web: tombol resmi dari skrip Google, hasilnya datang lewat `authenticationEvents`.
/// Android: tombol biasa yang memanggil `authenticate()`.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({super.key, this.on_signed_in});

  final VoidCallback? on_signed_in;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? events;
  Future<void>? ready;
  var busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    if (google_renders_button) {
      ready = Google.ready();
      events = GoogleSignIn.instance.authenticationEvents.listen(on_event, onError: on_google_error);
    }
  }

  @override
  void dispose() {
    events?.cancel();
    super.dispose();
  }

  void on_event(GoogleSignInAuthenticationEvent event) {
    if (event is GoogleSignInAuthenticationEventSignIn) exchange(event.user.authentication.idToken);
  }

  void on_google_error(Object failure) {
    if (failure is GoogleSignInException && failure.code == GoogleSignInExceptionCode.canceled) return;
    if (mounted) setState(() => error = _failed);
  }

  Future<void> tap_native() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Google.ready();
      if (!GoogleSignIn.instance.supportsAuthenticate()) throw StateError('authenticate not supported');
      final account = await GoogleSignIn.instance.authenticate();
      await exchange(account.authentication.idToken);
    } catch (failure) {
      if (mounted) setState(() => busy = false);
      on_google_error(failure);
    }
  }

  Future<void> exchange(String? id_token) async {
    if (id_token == null) {
      if (mounted) setState(() => error = _failed);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final done = widget.on_signed_in;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final claim = await Auth.instance.sign_in_with_id_token(id_token, Google.platform);
      if (claim == 'kept_existing') messenger?.showSnackBar(const SnackBar(content: Text(kept_existing_notice)));
      done?.call();
    } catch (failure) {
      if (mounted) setState(() => error = failure is ApiError ? failure.message : _failed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget button;
    if (google_renders_button) {
      button = SizedBox(
        width: 280,
        height: 44,
        child: FutureBuilder<void>(
          future: ready,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const WText(
                'Google sign-in could not load. Reload the page and try again.',
                className: 'font-sans text-meta text-ink',
              );
            }
            if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
            return IgnorePointer(ignoring: busy, child: google_web_button());
          },
        ),
      );
    } else {
      button = OutlinedButton(onPressed: busy ? null : tap_native, child: const Text('Continue with Google'));
    }
    return WDiv(
      className: 'flex flex-col items-start gap-3',
      children: [
        button,
        if (error != null) Semantics(liveRegion: true, child: WText(error!, className: 'font-sans text-meta text-ink')),
      ],
    );
  }
}
