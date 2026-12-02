import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../application/auth_controller.dart';
import '../data/identity_gateway.dart';
import '../domain/app_user.dart';
import 'phone_auth_screen.dart';

/// Email/password + Google sign-in and sign-up, mirroring
/// `frontend/src/pages/AuthScreen.js`. On success the router sends the user
/// to the home for their role.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _obscure = true;
  UserRole _role = UserRole.devotee;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    if (_isRegister) {
      await auth.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
        phone: _phone.text.trim(),
      );
    } else {
      await auth.signInWithEmail(_email.text, _password.text);
    }
    _showErrorIfAny();
  }

  Future<void> _google() async {
    await ref
        .read(authControllerProvider.notifier)
        .signInWithGoogle(role: _isRegister ? _role : null);
    _showErrorIfAny();
  }

  /// Phone OTP. At sign-up the chosen role and typed name go with it, like
  /// the other sign-in methods.
  void _openPhoneAuth() {
    if (_isRegister && _name.text.trim().isEmpty) {
      showSnack(context, 'Please enter your name', error: true);
      return;
    }
    context.push(
      '/login/phone',
      extra: PhoneAuthArgs(
        isRegister: _isRegister,
        role: _isRegister ? _role : null,
        name: _isRegister ? _name.text.trim() : null,
      ),
    );
  }

  void _showErrorIfAny() {
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      showSnack(context, friendlyAuthError(state.error!), error: true);
    }
  }

  Future<void> _forgotPassword() async {
    final email = await promptText(
      context,
      title: context.tr('auth.resetPassword', 'Reset Password'),
      hint: context.tr('auth.email', 'Email'),
      initial: _email.text,
      keyboardType: TextInputType.emailAddress,
    );
    if (email == null || email.isEmpty || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(authControllerProvider.notifier).sendPasswordReset(email),
      success: 'Password reset email sent to $email',
    );
  }

  String _roleLabel(UserRole r) => switch (r) {
        UserRole.devotee => context.tr('auth.devotee', 'Devotee'),
        UserRole.priest => context.tr('auth.priest', 'Priest'),
        UserRole.astrologer => context.tr('auth.astrologer', 'Astrologer'),
        UserRole.shopOwner => context.tr('auth.shopOwner', 'Shop Owner'),
        _ => r.apiValue,
      };

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'ॐ',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 56, color: AppColors.saffron),
                    ),
                    Text(
                      context.tr('common.appName', 'Divine App'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister
                          ? context.tr('auth.register', 'Register')
                          : context.tr('auth.login', 'Login'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    if (_isRegister) ...[
                      Text(
                        context.tr('auth.selectRole', 'I am a'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in UserRole.selfRegistrable)
                            ChoiceChip(
                              key: Key('role_${r.apiValue}'),
                              label: Text(_roleLabel(r)),
                              selected: _role == r,
                              selectedColor: AppColors.saffronLight,
                              onSelected: (_) => setState(() => _role = r),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('name_field'),
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: context.tr('profile.name', 'Name'),
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Please enter your name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText:
                              '${context.tr('auth.phone', 'Phone')} (optional)',
                          prefixIcon: const Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const Key('email_field'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: context.tr('auth.email', 'Email'),
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty) return 'Please enter your email';
                        if (!s.contains('@') || !s.contains('.')) {
                          return 'Please enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('password_field'),
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: context.tr('auth.password', 'Password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off,
                          ),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Please enter your password';
                        }
                        if (_isRegister && v.length < 6) {
                          return 'Password should be at least 6 characters';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (!_isRegister)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: loading ? null : _forgotPassword,
                          child: Text(
                            context.tr(
                              'auth.forgotPassword',
                              'Forgot Password?',
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('submit_button'),
                      onPressed: loading ? null : _submit,
                      child: loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isRegister
                                  ? context.tr('auth.register', 'Register')
                                  : context.tr('auth.login', 'Login'),
                            ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('google_button'),
                      onPressed: loading ? null : _google,
                      icon: const Text(
                        'G',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.saffronDark,
                        ),
                      ),
                      label: Text(
                        context.tr(
                          'auth.loginWithGoogle',
                          'Continue with Google',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('phone_button'),
                      onPressed: loading ? null : _openPhoneAuth,
                      icon: const Icon(
                        Icons.phone_android,
                        color: AppColors.saffronDark,
                      ),
                      label: Text(
                        context.tr(
                          'auth.loginWithPhone',
                          'Continue with Phone (OTP)',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      key: const Key('toggle_mode'),
                      onPressed: loading
                          ? null
                          : () => setState(() => _isRegister = !_isRegister),
                      child: Text(
                        _isRegister
                            ? context.tr(
                                'auth.haveAccount',
                                'Already have an account? Login',
                              )
                            : context.tr(
                                'auth.noAccount',
                                "Don't have an account? Register",
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _LanguagePicker(),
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

class _LanguagePicker extends ConsumerWidget {
  const _LanguagePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(languageProvider);
    return Center(
      child: DropdownButton<String>(
        value: code,
        underline: const SizedBox.shrink(),
        icon: const Icon(Icons.translate, size: 18),
        items: [
          for (final l in supportedLanguages)
            DropdownMenuItem(value: l.code, child: Text(l.nativeName)),
        ],
        onChanged: (c) {
          if (c != null) ref.read(languageProvider.notifier).setLanguage(c);
        },
      ),
    );
  }
}
