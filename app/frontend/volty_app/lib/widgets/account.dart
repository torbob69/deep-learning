import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart' hide tracking;

import '../data/api.dart';
import '../data/auth.dart';
import '../theme.dart';
import 'brand.dart';
import 'logo.dart';

/// Foto profil Google kecil; huruf depan kalau foto tidak ada atau gagal dimuat.
class Avatar extends StatelessWidget {
  const Avatar(this.user, {super.key, this.size = 24});

  final AuthUser user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = user.display_name;
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: surface_violet, shape: BoxShape.circle),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
        style: TextStyle(fontSize: size * 0.5, color: ink, fontWeight: FontWeight.w500),
      ),
    );
    final picture = user.picture;
    if (picture == null || !picture.startsWith('https://')) return initial;
    return ClipOval(
      child: Image.network(picture, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => initial),
    );
  }
}

/// Baris akun di dasar sidebar: "Sign in" atau foto + nama, dengan gerigi ke Settings di kanannya.
class AccountItem extends StatelessWidget {
  const AccountItem({super.key, this.selected = false});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final label = Theme.of(context).textTheme.labelLarge!;
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: Auth.instance.user,
      builder: (context, user, _) {
        final Widget row;
        if (user == null) {
          row = Tappable(
            on_tap: () => Navigator.pushNamed(context, '/sign-in'),
            corner: 8,
            child: WDiv(
              className: 'px-3 py-[11px]',
              child: Text(
                'Sign in',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: label.copyWith(color: muted, fontWeight: FontWeight.w400),
              ),
            ),
          );
        } else {
          row = Tooltip(
            message: user.email,
            child: Tappable(
              on_tap: () => open_settings(context),
              selected: selected,
              color: selected ? surface : Colors.transparent,
              corner: 8,
              child: WDiv(
                className: 'px-3 py-[10px]',
                child: WDiv(
                  className: 'flex flex-row items-center gap-2.5 axis-max',
                  children: [
                    Avatar(user),
                    Flexible(
                      child: Text(
                        user.display_name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: label.copyWith(color: ink, fontWeight: FontWeight.w400),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return WDiv(
          className: 'flex flex-row items-center gap-1 axis-max',
          children: [Expanded(child: row), SettingsButton(selected: selected)],
        );
      },
    );
  }
}

void open_settings(BuildContext context) {
  Navigator.pushNamedAndRemoveUntil(context, '/settings', (_) => false);
}

/// Gerigi kecil ke Settings: abu-abu, putih saat disorot, ungu saat Settings terbuka.
class SettingsButton extends StatefulWidget {
  const SettingsButton({super.key, this.selected = false});

  final bool selected;

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton> {
  var hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected ? primary_strong : (hovered ? ink : muted);
    return Tooltip(
      message: 'Settings',
      child: MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: Tappable(
          on_tap: () => open_settings(context),
          selected: widget.selected,
          hover: Colors.transparent,
          corner: 8,
          child: SizedBox.square(dimension: 44, child: Icon(settings_icon, size: 19, color: color)),
        ),
      ),
    );
  }
}

Future<void> sign_out(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await Auth.instance.sign_out();
  messenger?.showSnackBar(const SnackBar(content: Text('Signed out.')));
}

/// Hapus akun dengan mengetik DELETE. Server menolak (403) kalau login sudah lebih dari 10 menit lalu.
Future<void> confirm_delete(BuildContext context) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final deleted = await showDialog<bool>(context: context, builder: (_) => const _DeleteDialog());
  if (deleted != true) return;
  navigator.pushNamedAndRemoveUntil('/', (_) => false);
  messenger?.showSnackBar(const SnackBar(content: Text('Your account was deleted.')));
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final typed = TextEditingController();
  var busy = false;
  String? error;

  @override
  void dispose() {
    typed.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Auth.instance.delete_account();
      if (mounted) Navigator.of(context).pop(true);
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = failure is ApiError ? failure.message : 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = typed.text == 'DELETE' && !busy;
    return AlertDialog(
      title: const Text('Delete account'),
      content: SizedBox(
        width: 400,
        child: WDiv(
          className: 'flex flex-col items-stretch gap-3',
          children: [
            const WText(
              'This deletes your account and its practice portfolio for good. Type DELETE to confirm.',
              className: 'font-sans text-body text-ink',
            ),
            TextField(
              controller: typed,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => ready ? submit() : null,
            ),
            if (error != null) Semantics(liveRegion: true, child: WText(error!, className: 'font-sans text-meta text-ink')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(onPressed: ready ? submit : null, child: const Text('Delete')),
      ],
    );
  }
}
