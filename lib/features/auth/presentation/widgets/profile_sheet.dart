import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../providers/auth_provider.dart';

/// "TripBuddy 1.0.0 (3)", read from the installed app (set by the build).
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
    return 'TripBuddy ${info.version}$build';
  } catch (_) {
    return 'TripBuddy';
  }
});

Future<void> showProfileSheet(BuildContext context) {
  return showAppSheet(
    context,
    title: 'Your profile',
    builder: (_) => const _ProfileBody(),
  );
}

class _ProfileBody extends ConsumerStatefulWidget {
  const _ProfileBody();

  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: ref.read(authProvider).user?.displayName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await ref.read(authProvider.notifier).updateDisplayName(_name.text.trim());
      await ref.read(tripsProvider.notifier).refresh();
      if (mounted) showSnack(context, 'Name updated');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    final isDemo = ref.read(authProvider).isDemo;
    final ok = await confirmAction(
      context,
      title: isDemo ? 'Exit demo?' : 'Sign out?',
      message: isDemo
          ? 'Demo changes will be discarded.'
          : "You'll need your email and password to sign back in.",
      confirmLabel: isDemo ? 'Exit demo' : 'Sign out',
      destructive: true,
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final themeMode = ref.watch(themeModeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayCard(
          color: p.tile(AppColors.tileLavender),
          radius: 20,
          child: Row(
          children: [
            UserAvatar(name: user?.displayName ?? '?', seed: user?.id, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user?.displayName ?? '',
                    style: AppTypography.headlineSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  if (auth.isDemo)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Demo mode',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Text(user?.email ?? '', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        ),
        const SizedBox(height: 24),
        const FieldLabel('Display name'),
        Form(
          key: _formKey,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _name,
                  validator: Validators.displayName,
                  textCapitalization: TextCapitalization.words,
                  onFieldSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    hintText: 'Your name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const FieldLabel('Appearance'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('Auto')),
            ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Dark')),
          ],
          selected: {themeMode},
          showSelectedIcon: false,
          onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).setMode(s.first),
        ),
        const SizedBox(height: 28),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
          label: Text(
            auth.isDemo ? 'Exit demo' : 'Sign out',
            style: const TextStyle(color: AppColors.error),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          ref.watch(appVersionProvider).valueOrNull ?? 'TripBuddy',
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: p.textTertiary),
        ),
      ],
    );
  }
}
