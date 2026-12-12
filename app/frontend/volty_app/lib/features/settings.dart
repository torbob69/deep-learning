import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/auth.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/duotone_icon.dart';
import '../widgets/glass.dart';
import '../widgets/logo.dart';
import '../widgets/sign_in.dart';
import '../widgets/trade_bird.dart';
import 'learn.dart';

const username_help = '2 to 24 characters: letters, numbers, spaces, . _ -';
const username_rejected = 'That username is not allowed';
const app_version = '1.0.0';

const _caret_icon = IconData(0xe13a, fontFamily: 'Phosphor');
const _pencil_icon = IconData(0xe3b4, fontFamily: 'Phosphor');
const _row_hover = Color(0x0AFFFFFF);
const _version_chip = Color(0x14FFFFFF);

final _username_pattern = RegExp(r'^[\p{L}\p{N} ._-]+$', unicode: true);

/// Kosong juga sah: artinya kembali ke nama Google.
bool valid_username(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return true;
  return trimmed.length >= 2 && trimmed.length <= 24 && _username_pattern.hasMatch(trimmed);
}

TextStyle _text(double size, {Color color = ink, FontWeight weight = FontWeight.w400}) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight, letterSpacing: tracking(size));

/// Akun, sesi, hapus akun, dan About. Tanpa kotak: kelompok dipisah jarak, hanya header ungu yang berbentuk tegas.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: MediaQuery.sizeOf(context).width < 600 ? 28 : 36);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ValueListenableBuilder<AuthUser?>(
          valueListenable: Auth.instance.user,
          builder: (context, user, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageTitle('Settings'),
              const SizedBox(height: 24),
              if (user == null) ...[
                const _SignedOut(),
                gap,
                const _Group(kind: DuotoneKind.info, label: 'App', rows: [_AboutRow()]),
              ] else ...[
                _ProfileHeader(user),
                gap,
                _AccountGroup(key: ValueKey(user.id), user: user),
                gap,
                const _Group(kind: DuotoneKind.sign_out, label: 'Session', rows: [_SignOutRow(), _AboutRow()]),
                gap,
                const _Group(kind: DuotoneKind.trash, label: 'Danger zone', danger: true, rows: [_DeleteRow()]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader(this.user);

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final has_picture = (user.picture ?? '').startsWith('https://');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(16)),
      child: Row(
        spacing: 14,
        children: [
          if (has_picture) Avatar(user, size: 56) else const _BirdAvatar(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Semantics(
                  header: true,
                  child: Text(user.display_name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: _text(size_heading, color: Colors.white, weight: FontWeight.w500)),
                ),
                Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text(size_meta, color: wing_far_color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BirdAvatar extends StatelessWidget {
  const _BirdAvatar();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(child: CustomPaint(size: const Size.square(56), painter: _BirdAvatarPainter()));
  }
}

class _BirdAvatarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(size.center(Offset.zero), size.width / 2, Paint()..color = primary_soft);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(0.8);
    paint_bird(canvas, const Offset(-bird_width / 2, -bird_height / 2 - 1), const BirdPose());
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BirdAvatarPainter old) => false;
}

class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _GroupHeading(DuotoneKind.user, 'Account'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Text('Sign in to choose a username and keep your practice portfolio.', style: _text(size_body, color: muted)),
        ),
        const Padding(padding: EdgeInsets.only(left: 12), child: GoogleSignInButton()),
      ],
    );
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.kind, this.label, {this.danger = false});

  final DuotoneKind kind;
  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(
        spacing: 10,
        children: [
          DuotoneIcon(kind, danger: danger),
          Semantics(header: true, child: Text(label, style: _text(size_body, weight: FontWeight.w500))),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.kind, required this.label, required this.rows, this.danger = false});

  final DuotoneKind kind;
  final String label;
  final List<Widget> rows;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GroupHeading(kind, label, danger: danger),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const _Hairline(),
          rows[i],
        ],
      ],
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SizedBox(height: 1, child: ColoredBox(color: surface_violet)));
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.on_tap, this.sub, this.trailing, this.danger = false});

  final String label;
  final String? sub;
  final Widget? trailing;
  final VoidCallback on_tap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      on_tap: on_tap,
      corner: 10,
      hover: danger ? loss.withValues(alpha: 0.18) : _row_hover,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text(label, style: _text(size_body, color: danger ? loss_text : ink)),
                    if (sub != null) Text(sub!, style: _text(size_meta, color: muted)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _SignOutRow extends StatelessWidget {
  const _SignOutRow();

  @override
  Widget build(BuildContext context) => _Row(label: 'Sign out', on_tap: () => sign_out(context));
}

class _DeleteRow extends StatelessWidget {
  const _DeleteRow();

  @override
  Widget build(BuildContext context) => _Row(
        label: 'Delete account',
        sub: 'Erases your portfolio for good',
        danger: true,
        trailing: const Icon(_caret_icon, size: 18, color: loss_text),
        on_tap: () => confirm_delete(context),
      );
}

class _AboutRow extends StatelessWidget {
  const _AboutRow();

  @override
  Widget build(BuildContext context) => _Row(
        label: 'About volty',
        trailing: Row(
          spacing: 8,
          children: [
            Text('v$app_version', style: _text(size_body, color: muted)),
            const Icon(_caret_icon, size: 18, color: muted),
          ],
        ),
        on_tap: () => show_about(context),
      );
}

class _AccountGroup extends StatefulWidget {
  const _AccountGroup({super.key, required this.user});

  final AuthUser user;

  @override
  State<_AccountGroup> createState() => _AccountGroupState();
}

class _AccountGroupState extends State<_AccountGroup> {
  late final field = TextEditingController(text: widget.user.username ?? '');
  var editing = false;
  var busy = false;
  String? error;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  String get current => (Auth.instance.user.value?.username ?? '').trim();

  bool get can_save => !busy && field.text.trim() != current && valid_username(field.text);

  void start_edit() {
    setState(() {
      field.text = current;
      error = null;
      editing = true;
    });
  }

  void cancel() {
    setState(() {
      field.text = current;
      error = null;
      editing = false;
    });
  }

  Future<void> save() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Auth.instance.save_username(field.text.trim());
      if (!mounted) return;
      setState(() {
        busy = false;
        editing = false;
        field.text = current;
      });
      show_toast(messenger, 'Username saved');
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
    final problem = error != null || invalid;
    final hint_name = (user.name ?? '').trim().isEmpty ? user.email.split('@').first : user.name!.trim();
    final save_button = FilledButton(onPressed: can_save ? save : null, child: const Text('Save'));
    final cancel_button = OutlinedButton(onPressed: busy ? null : cancel, child: const Text('Cancel'));
    final input = TextField(
      key: const ValueKey('username'),
      controller: field,
      autofocus: true,
      decoration: InputDecoration(hintText: hint_name),
      onChanged: (_) => setState(() => error = null),
      onSubmitted: (_) => can_save ? save() : null,
    );

    final Widget row;
    if (editing) {
      row = Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Semantics(label: 'Username', child: input),
            LayoutBuilder(
              builder: (context, box) => box.maxWidth < 360
                  ? Row(spacing: 8, children: [Expanded(child: save_button), Expanded(child: cancel_button)])
                  : Row(spacing: 8, children: [save_button, cancel_button]),
            ),
            Semantics(
              liveRegion: true,
              child: Text(error ?? username_help, style: _text(size_meta, color: problem ? loss_text : muted)),
            ),
          ],
        ),
      );
    } else {
      row = _Row(
        label: 'Username',
        sub: 'Shown in the sidebar',
        on_tap: start_edit,
        trailing: Row(
          spacing: 8,
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(user.display_name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text(size_body, color: muted)),
            ),
            const Icon(_pencil_icon, size: 18, color: muted),
          ],
        ),
      );
    }
    return _Group(kind: DuotoneKind.user, label: 'Account', rows: [row]);
  }
}

Future<void> show_about(BuildContext context) {
  if (MediaQuery.sizeOf(context).width >= 600) {
    return show_glass_dialog<void>(context, max_width: 420, builder: (_) => const _AboutSheet());
  }
  return show_glass_sheet(
    context,
    builder: (_) => const GlassSurface(
      corners: BorderRadius.vertical(top: Radius.circular(radius)),
      child: SafeArea(child: _AboutSheet()),
    ),
  );
}

class _AboutSheet extends StatefulWidget {
  const _AboutSheet();

  @override
  State<_AboutSheet> createState() => _AboutSheetState();
}

class _AboutSheetState extends State<_AboutSheet> {
  var glossary = false;

  @override
  Widget build(BuildContext context) {
    final max_height = MediaQuery.sizeOf(context).height * 0.6;
    final close = OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (glossary) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => setState(() => glossary = false), child: const Text('Back')),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: max_height),
              child: const SingleChildScrollView(child: LearnContent(compact: true)),
            ),
          ] else ...[
            Row(
              spacing: 10,
              children: [
                const AppMark(),
                const Text('volty', style: wordmark_style),
                DecoratedBox(
                  decoration: BoxDecoration(color: _version_chip, borderRadius: BorderRadius.circular(6)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    child: Text('v$app_version', style: _text(12, color: muted, weight: FontWeight.w500)),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => setState(() => glossary = true), child: const Text('Glossary')),
            ),
          ],
          close,
        ],
      ),
    );
  }
}
