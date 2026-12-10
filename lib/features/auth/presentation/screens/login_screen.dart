import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/supabase/supabase_config.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/illustrations.dart';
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
    final configured = SupabaseConfig.client != null;

    return Scaffold(
      backgroundColor: TB.bg,
      body: TbDotted(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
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
                                color: TB.sun,
                                shape: BoxShape.circle,
                                border: Border.all(color: TB.ink, width: 2),
                              ),
                            ),
                            const SuitcaseBuddy(size: 110),
                          ],
                        ),
                      ),
                    ).animate().scale(begin: const Offset(0.8, 0.8), duration: 400.ms, curve: Curves.easeOutBack),
                    const SizedBox(height: 14),
                    Text(
                      'YOUR TRIP CREW APP',
                      textAlign: TextAlign.center,
                      style: TB.label(11.5, color: TB.eyebrow, spacing: 1.4),
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      const TextSpan(children: [
                        TextSpan(text: 'Trip'),
                        TextSpan(text: 'Buddy', style: TextStyle(color: TB.blue)),
                      ]),
                      textAlign: TextAlign.center,
                      style: TB.h(34),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Plan trips, split bills and pay each other back\nby UPI with your travel crew.',
                      textAlign: TextAlign.center,
                      style: TB.t(14, color: TB.muted),
                    ),
                    const SizedBox(height: 28),
                    if (!configured)
                      const _Banner(
                        error: true,
                        text: "This copy of TripBuddy isn't connected to a server, so you can't sign in. "
                            'Please download the latest version from the link your friend shared.',
                      )
                    else
                      TbCard(
                        radius: 22,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TbScopeSwitch<bool>(
                              options: const [(false, 'Sign in', 'user'), (true, 'Create account', 'plus')],
                              selected: _isSignUp,
                              onChanged: _toggleMode,
                            ),
                            const SizedBox(height: 18),
                            Form(
                              key: _formKey,
                              child: AutofillGroup(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    AnimatedSize(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                      child: _isSignUp
                                          ? Padding(
                                              padding: const EdgeInsets.only(bottom: 14),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                                children: [
                                                  Text('Your name', style: TB.label(11, color: TB.muted, spacing: 0.6)),
                                                  const SizedBox(height: 7),
                                                  TextFormField(
                                                    controller: _nameController,
                                                    validator: Validators.displayName,
                                                    textCapitalization: TextCapitalization.words,
                                                    textInputAction: TextInputAction.next,
                                                    autofillHints: const [AutofillHints.name],
                                                    decoration: const InputDecoration(
                                                      hintText: 'What should friends call you?',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : const SizedBox(width: double.infinity),
                                    ),
                                    Text('Email', style: TB.label(11, color: TB.muted, spacing: 0.6)),
                                    const SizedBox(height: 7),
                                    TextFormField(
                                      controller: _emailController,
                                      validator: Validators.email,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autocorrect: false,
                                      autofillHints: const [AutofillHints.email],
                                      decoration: const InputDecoration(hintText: 'you@example.com'),
                                    ),
                                    const SizedBox(height: 14),
                                    Text('Password', style: TB.label(11, color: TB.muted, spacing: 0.6)),
                                    const SizedBox(height: 7),
                                    TextFormField(
                                      controller: _passwordController,
                                      validator: Validators.password,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      autofillHints: [_isSignUp ? AutofillHints.newPassword : AutofillHints.password],
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: InputDecoration(
                                        hintText: _isSignUp ? 'At least 6 characters' : 'Your password',
                                        suffixIcon: IconButton(
                                          tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                          icon: Icon(
                                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                            color: TB.faint,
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
                              _Banner(error: true, text: authState.error!),
                            ],
                            if (authState.info != null) ...[
                              const SizedBox(height: 16),
                              _Banner(error: false, text: authState.info!),
                            ],
                            const SizedBox(height: 22),
                            TbPrimaryButton(
                              label: _isSignUp ? 'Create account' : 'Sign in',
                              icon: _isSignUp ? 'plus' : 'arrow',
                              onPressed: _submit,
                              loading: authState.isLoading,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    Text(
                      'Your trips, expenses and UPI ID are only shared with people in your trips.',
                      textAlign: TextAlign.center,
                      style: TB.t(12, color: TB.faint),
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
  final bool error;
  final String text;
  const _Banner({required this.error, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = error ? TB.red : TB.green;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error ? Icons.error_outline_rounded : Icons.mark_email_read_outlined, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TB.t(13, height: 1.4))),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: -0.1, end: 0);
  }
}
