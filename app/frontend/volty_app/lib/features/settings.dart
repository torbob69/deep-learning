import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/auth.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../widgets/sign_in.dart';
import 'learn.dart';

const username_help = 'Shown in the sidebar. 2 to 24 characters: letters, numbers, spaces, . _ -';
const username_rejected = 'That username is not allowed';

final _username_pattern = RegExp(r'^[\p{L}\p{N} ._-]+$', unicode: true);

/// Kosong juga sah: artinya kembali ke nama Google.
bool valid_username(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return true;
  return trimmed.length >= 2 && trimmed.length <= 24 && _username_pattern.hasMatch(trimmed);
}

const _heading_class = 'font-sans text-heading font-medium leading-[22.1] text-ink';
const _body_class = 'font-sans text-body font-normal text-ink';
const _muted_class = 'font-sans text-body font-normal text-muted';
const _meta_class = 'font-sans text-meta font-normal text-muted';

/// Akun, sesi, hapus akun, dan penjelasan aplikasi. Bagian dipisah jarak, tanpa kartu atau garis.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ValueListenableBuilder<AuthUser?>(
          valueListenable: Auth.instance.user,
          builder: (context, user, _) => WDiv(
            className: 'flex flex-col items-stretch',
            children: [
              const PageTitle('Settings'),
              WDiv(className: 'h-8'),
              if (user == null) const _SignedOut() else ...[
                _AccountSection(key: ValueKey(user.id), user: user),
                WDiv(className: 'h-12'),
                const _SessionSection(),
              ],
              WDiv(className: 'h-12'),
              const _Heading('About volty'),
              WDiv(className: 'h-1'),
              const LearnContent(compact: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: WText(text, className: _heading_class, textStyle: TextStyle(letterSpacing: tracking(size_heading))),
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'flex flex-col items-start gap-3',
      children: [
        const _Heading('Account'),
        const WText('Sign in to choose a username and keep your practice portfolio.', className: _muted_class),
        WDiv(className: 'h-2'),
        const GoogleSignInButton(),
      ],
    );
  }
}

class _AccountSection extends StatefulWidget {
  const _AccountSection({super.key, required this.user});

  final AuthUser user;

  @override
  State<_AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<_AccountSection> {
  late final field = TextEditingController(text: widget.user.username ?? '');
  var busy = false;
  var saved = false;
  String? error;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  String get current => (Auth.instance.user.value?.username ?? '').trim();

  bool get can_save => !busy && field.text.trim() != current && valid_username(field.text);

  Future<void> save() async {
    setState(() {
      busy = true;
      saved = false;
      error = null;
    });
    try {
      await Auth.instance.save_username(field.text.trim());
      if (!mounted) return;
      setState(() {
        busy = false;
        saved = true;
        field.text = current;
      });
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        busy = false;
        if (failure is ApiError && failure.status == 422) {
          error = username_rejected;
        } else if (failure is ApiError) {
          error = failure.message;
        } else {
          error = 'Something went wrong. Please try again.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final invalid = !valid_username(field.text);
    final text_style = TextStyle(fontSize: size_body, color: ink, letterSpacing: tracking(size_body));
    return WDiv(
      className: 'flex flex-col items-stretch',
      children: [
        const _Heading('Account'),
        WDiv(className: 'h-5'),
        WDiv(
          className: 'flex flex-row items-center gap-3',
          children: [
            Avatar(user, size: 40),
            Flexible(
              child: WDiv(
                className: 'flex flex-col items-start gap-0.5',
                children: [
                  WText(user.display_name, className: _body_class),
                  WText(user.email, className: _meta_class),
                ],
              ),
            ),
          ],
        ),
        WDiv(className: 'h-6'),
        Field(
          'Username',
          child: TextField(
            key: const ValueKey('username'),
            controller: field,
            style: text_style,
            decoration: InputDecoration(
              hintText: (user.name ?? '').trim().isEmpty ? user.email.split('@').first : user.name!.trim(),
              hintStyle: text_style.copyWith(color: muted),
              filled: false,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: const UnderlineInputBorder(borderSide: BorderSide(color: border)),
              enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: border)),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: primary_strong, width: 1.5)),
            ),
            onChanged: (_) => setState(() {
              saved = false;
              error = null;
            }),
            onSubmitted: (_) => can_save ? save() : null,
          ),
        ),
        WDiv(className: 'h-2'),
        Text(
          username_help,
          style: TextStyle(fontSize: size_meta, color: invalid ? loss_text : muted, letterSpacing: tracking(size_meta)),
        ),
        WDiv(className: 'h-2'),
        WDiv(
          className: 'flex flex-row items-center gap-3',
          children: [
            _QuietButton('Save', on_pressed: can_save ? save : null),
            if (saved) Semantics(liveRegion: true, child: const WText('Saved', className: _meta_class)),
            if (error != null)
              Flexible(child: Semantics(liveRegion: true, child: WText(error!, className: 'font-sans text-meta text-ink'))),
          ],
        ),
      ],
    );
  }
}

class _SessionSection extends StatelessWidget {
  const _SessionSection();

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'flex flex-col items-start',
      children: [
        const _Heading('Session'),
        WDiv(className: 'h-3'),
        _QuietButton('Sign out', on_pressed: () => sign_out(context)),
        WDiv(className: 'h-10'),
        const _Heading('Delete account'),
        WDiv(className: 'h-2'),
        const WText('Deletes your account and its practice portfolio for good.', className: _muted_class),
        WDiv(className: 'h-2'),
        _QuietButton('Delete account...', color: loss_text, on_pressed: () => confirm_delete(context)),
      ],
    );
  }
}

/// Tombol teks yang hurufnya sejajar dengan judul di atasnya; latar saat disorot tetap punya ruang.
class _QuietButton extends StatelessWidget {
  const _QuietButton(this.label, {required this.on_pressed, this.color});

  final String label;
  final VoidCallback? on_pressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(-12, 0),
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(44, 44),
        ),
        onPressed: on_pressed,
        child: Text(label),
      ),
    );
  }
}
