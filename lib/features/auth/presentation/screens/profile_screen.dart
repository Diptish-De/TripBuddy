import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../guide/guide_screen.dart';
import '../../../payments/upi.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../../trips/presentation/trip_navigation.dart';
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

/// "Profile" tab: your name, your UPI QR, trips and sign out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      message: "You'll need your email and password to sign back in.",
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (ok) await ref.read(authProvider.notifier).logout();
  }

  Future<void> _shareApp(BuildContext context) async {
    final text = 'Plan trips and split bills with me on TripBuddy ✈️\n'
        'Download the Android app: ${AppConfig.appDownloadUrl.trim()}';
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(ShareParams(
        text: text,
        subject: 'TripBuddy',
        sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      ));
    } catch (_) {
      if (context.mounted) await copyToClipboard(context, text, label: 'Download link');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final trips = ref.watch(tripsProvider).valueOrNull ?? const [];
    final upcoming = trips.where((t) => t.isUpcoming || t.isOngoing).length;
    final past = trips.where((t) => t.isPast).length;
    final version = ref.watch(appVersionProvider).valueOrNull ?? 'TripBuddy';

    return TbDotted(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            const TbPageHeader(title: 'Profile'),
            _ProfileCard(
              name: user?.displayName ?? '',
              email: user?.email ?? '',
              seed: user?.id,
              onEdit: () => _showEditName(context),
            ),
            const _Label('Payments'),
            _SettingsCard(rows: [
              _SettingsRow(
                color: const Color(0xFFFFF0E8),
                icon: 'qr',
                tone: TbTone.blue,
                title: 'My UPI QR',
                subtitle: user?.hasUpi == true ? user!.upiId! : 'Add it so friends can pay you back',
                trailing: user?.hasUpi == true ? null : const TbPill.sun('Add'),
                onTap: () => showUpiSetupSheet(context),
              ),
              if (AppConfig.hasDownloadUrl)
                _SettingsRow(
                  color: const Color(0xFFE3F7EE),
                  icon: 'share',
                  tone: TbTone.green,
                  title: 'Share TripBuddy',
                  subtitle: 'Send friends the download link',
                  onTap: () => _shareApp(context),
                ),
            ]),
            const _Label('Your trips'),
            _SettingsCard(rows: [
              _SettingsRow(
                color: Colors.white,
                icon: 'trips',
                tone: TbTone.blue,
                title: trips.length == 1 ? '1 trip' : '${trips.length} trips',
                subtitle: trips.isEmpty ? 'Create or join one from Home' : '$upcoming active · $past past',
                onTap: trips.isEmpty ? null : () => showTripPickerSheet(context),
              ),
            ]),
            const _Label('Help'),
            _SettingsCard(rows: [
              _SettingsRow(
                color: const Color(0xFFF2EDFF),
                icon: 'help',
                tone: TbTone.violet,
                title: 'How to use TripBuddy',
                subtitle: '6 quick steps, from creating a trip to settling up',
                onTap: () => openGuide(context),
              ),
            ]),
            const _Label('Account'),
            _SettingsCard(rows: [
              _SettingsRow(
                color: Colors.white,
                icon: 'logout',
                tone: TbTone.coral,
                title: 'Sign out',
                subtitle: user?.email ?? '',
                showArrow: false,
                onTap: () => _signOut(context, ref),
              ),
            ]),
            const SizedBox(height: 22),
            Center(child: Text(version, style: TB.t(12, color: TB.faint))),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final String name;
  final String email;
  final String? seed;
  final VoidCallback onEdit;
  const _ProfileCard({required this.name, required this.email, required this.seed, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE9E4FF),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: TB.cardBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 5))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(left: -25, top: 12, child: _Ring(size: 50, color: const Color(0xFFFF8068))),
          Positioned(right: -12, bottom: 20, child: _Ring(size: 30, color: const Color(0xFF58C9A5))),
          Padding(
            padding: const EdgeInsets.all(21),
            child: Center(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Color(0xFFFFF3A6), spreadRadius: 5)],
                        ),
                        child: UserAvatar(name: name.isEmpty ? '?' : name, seed: seed, size: 76),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: GestureDetector(
                          onTap: onEdit,
                          child: Container(
                            width: 29,
                            height: 29,
                            decoration: BoxDecoration(
                              color: TB.blue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: const Center(child: TbIcon('edit', size: 13, color: Colors.white)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(name, textAlign: TextAlign.center, style: TB.h(21)),
                  const SizedBox(height: 3),
                  Text(email, textAlign: TextAlign.center, style: TB.t(12.5, color: TB.muted)),
                  const SizedBox(height: 14),
                  TbTextButton(label: 'Edit profile', onTap: onEdit),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final double size;
  final Color color;
  const _Ring({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 3)),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 0, 9),
      child: Text(text.toUpperCase(), style: TB.label(11, spacing: 1.4)),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> rows;
  const _SettingsCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TB.cardBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 5))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: TB.border),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final Color color;
  final String icon;
  final TbTone tone;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool showArrow;
  final VoidCallback? onTap;

  const _SettingsRow({
    required this.color,
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.showArrow = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                TbIconBox(icon, tone: tone, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TB.t(14, weight: FontWeight.w700)),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.t(12, color: TB.muted)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (showArrow && onTap != null) ...[
                  const SizedBox(width: 6),
                  const TbIcon('arrow', size: 18, color: TB.faint),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Edit name ─────────────────────────────

Future<void> _showEditName(BuildContext context) {
  return showAppSheet(
    context,
    title: 'Edit profile',
    subtitle: 'This is the name your friends see in the trip.',
    builder: (_) => const _EditNameForm(),
  );
}

class _EditNameForm extends ConsumerStatefulWidget {
  const _EditNameForm();

  @override
  ConsumerState<_EditNameForm> createState() => _EditNameFormState();
}

class _EditNameFormState extends ConsumerState<_EditNameForm> {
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
      if (!mounted) return;
      showSnack(context, 'Name updated');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Your name'),
          TextFormField(
            controller: _name,
            autofocus: true,
            validator: Validators.displayName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _save(),
            decoration: const InputDecoration(hintText: 'e.g. Priya Sharma'),
          ),
          const SizedBox(height: 20),
          TbPrimaryButton(label: 'Save', loading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
