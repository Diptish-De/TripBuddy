import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/supabase/supabase_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/playful.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSignUp = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final notifier = ref.read(authProvider.notifier);
    if (_isSignUp) {
      await notifier.signUp(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
      );
      // After "check your inbox", switch to sign-in so they can log in next.
      if (mounted && ref.read(authProvider).info != null) {
        setState(() => _isSignUp = false);
      }
    } else {
      await notifier.login(_emailController.text.trim(), _passwordController.text);
    }
  }

  void _toggleMode(bool signUp) {
    if (signUp == _isSignUp) return;
    ref.read(authProvider.notifier).clearMessages();
    setState(() => _isSignUp = signUp);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final p = context.palette;
    final cloud = SupabaseConfig.client != null;

    return Scaffold(
      body: DottedBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: SizedBox(
                          width: 132,
                          height: 120,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 104,
                                height: 104,
                                decoration: BoxDecoration(
                                  color: AppColors.sun,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.ink, width: 2),
                                ),
                              ),
                              const SuitcaseBuddy(size: 110),
                            ],
                          ),
                        ),
                      ).animate().scale(
                            begin: const Offset(0.8, 0.8),
                            duration: 400.ms,
                            curve: Curves.easeOutBack,
                          ),
                      const SizedBox(height: 14),
                      const Center(child: Eyebrow('Your trip crew app')),
                      const SizedBox(height: 4),
                      Text(
                        'TripBuddy',
                        textAlign: TextAlign.center,
                        style: AppTypography.displaySmall.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Plan trips, split bills and stay in sync\nwith your travel crew.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
                      ),
                      const SizedBox(height: 32),

                      if (!cloud)
                        const _Banner(
                          icon: Icons.cloud_off_rounded,
                          color: AppColors.warning,
                          text: 'Accounts are not configured in this build. You can still explore the demo.',
                        )
                      else
                        PlayCard(
                          padding: const EdgeInsets.all(18),
                          radius: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                        // Sign in / Create account toggle
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('Sign in')),
                            ButtonSegment(value: true, label: Text('Create account')),
                          ],
                          selected: {_isSignUp},
                          showSelectedIcon: false,
                          onSelectionChanged: (s) => _toggleMode(s.first),
                          style: const ButtonStyle(
                            visualDensity: VisualDensity(vertical: 1),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Form(
                          key: _formKey,
                          child: AutofillGroup(
                            child: Column(
                              children: [
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                  child: _isSignUp
                                      ? Padding(
                                          padding: const EdgeInsets.only(bottom: 14),
                                          child: TextFormField(
                                            controller: _nameController,
                                            validator: Validators.displayName,
                                            textCapitalization: TextCapitalization.words,
                                            textInputAction: TextInputAction.next,
                                            autofillHints: const [AutofillHints.name],
                                            decoration: const InputDecoration(
                                              labelText: 'Your name',
                                              hintText: 'What should friends call you?',
                                              prefixIcon: Icon(Icons.person_outline_rounded),
                                            ),
                                          ),
                                        )
                                      : const SizedBox(width: double.infinity),
                                ),
                                TextFormField(
                                  controller: _emailController,
                                  validator: Validators.email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    hintText: 'you@example.com',
                                    prefixIcon: Icon(Icons.alternate_email_rounded),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passwordController,
                                  validator: Validators.password,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: [_isSignUp ? AutofillHints.newPassword : AutofillHints.password],
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    hintText: _isSignUp ? 'At least 6 characters' : null,
                                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (authState.error != null) ...[
                          const SizedBox(height: 16),
                          _Banner(
                            icon: Icons.error_outline_rounded,
                            color: AppColors.error,
                            text: authState.error!,
                          ),
                        ],
                        if (authState.info != null) ...[
                          const SizedBox(height: 16),
                          _Banner(
                            icon: Icons.mark_email_read_outlined,
                            color: AppColors.success,
                            text: authState.info!,
                          ),
                        ],
                        const SizedBox(height: 24),
                        GradientButton(
                          text: _isSignUp ? 'Create account' : 'Sign in',
                          icon: _isSignUp ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded,
                          onPressed: _submit,
                          isLoading: authState.isLoading,
                        ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(child: Divider(color: p.border)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'just looking?',
                              style: AppTypography.caption.copyWith(color: p.textTertiary),
                            ),
                          ),
                          Expanded(child: Divider(color: p.border)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: authState.isLoading
                            ? null
                            : () => ref.read(authProvider.notifier).continueAsDemo(),
                        icon: Icon(Icons.explore_outlined, color: p.brand),
                        label: const Text('Explore the demo'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sample trip with fake data — nothing is saved or shared.',
                        textAlign: TextAlign.center,
                        style: AppTypography.caption.copyWith(color: p.textTertiary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Banner({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: p.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: AppTypography.bodySmall.copyWith(color: p.textPrimary)),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: -0.1, end: 0);
  }
}
