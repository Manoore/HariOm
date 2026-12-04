import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../application/auth_controller.dart';
import '../data/identity_gateway.dart';
import '../data/local_dev_identity.dart';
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

  /// Fills in a test account; signs straight in when its password was
  /// passed with `--dart-define` (see [Env.devDemoPassword]).
  Future<void> _pickLocal(String email) async {
    final password = email.startsWith('admin@')
        ? Env.devAdminPassword
        : Env.devDemoPassword;
    setState(() {
      _email.text = email;
      _password.text = password;
    });
    if (password.isNotEmpty) await _signInLocal();
  }

  Future<void> _signInLocal() async {
    if (!_formKey.currentState!.validate()) return;
    await ref
        .read(authControllerProvider.notifier)
        .signInLocal(_email.text, _password.text);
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
    final compact = MediaQuery.of(context).size.height < 720;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.maroonDark,
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              _Hero(
                subtitle: _isRegister
                    ? context.tr('auth.register', 'Register')
                    : context.tr('auth.login', 'Login'),
              ),
              Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height * 0.76,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                padding: EdgeInsets.fromLTRB(
                  24,
                  compact ? 20 : 28,
                  24,
                  24 + MediaQuery.of(context).padding.bottom,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                                    selectedColor: AppColors.saffron,
                                    labelStyle: TextStyle(
                                      color: _role == r
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    onSelected: (_) =>
                                        setState(() => _role = r),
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
                              labelText: context.tr(
                                'auth.password',
                                'Password',
                              ),
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility
                                      : Icons.visibility_off,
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
                          _GradientButton(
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
                                        ? context.tr(
                                            'auth.register',
                                            'Register',
                                          )
                                        : context.tr('auth.login', 'Login'),
                                  ),
                          ),
                          if (compact)
                            const SizedBox(height: 12)
                          else ...[
                            const SizedBox(height: 12),
                            const _OrDivider(),
                            const SizedBox(height: 16),
                          ],
                          OutlinedButton.icon(
                            key: const Key('google_button'),
                            onPressed: loading ? null : _google,
                            icon: const _GoogleMark(),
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
                                : () => setState(
                                    () => _isRegister = !_isRegister,
                                  ),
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
                          if (!_isRegister &&
                              ref.read(identityGatewayProvider)
                                  is LocalDevIdentityGateway)
                            _LocalAccounts(
                              loading: loading,
                              onPick: _pickLocal,
                              onSignIn: _signInLocal,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ).enter(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Glowing Om, brand name and the current mode on a temple gradient.
class _Hero extends StatelessWidget {
  const _Hero({required this.subtitle});
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    // Short screens (e.g. iPhone SE) get a slim one-row header so the
    // whole form, including "Don't have an account?", stays on screen.
    final compact = MediaQuery.of(context).size.height < 720;
    final orb = compact ? 56.0 : 76.0;
    final om =
        Container(
              width: orb,
              height: orb,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.gold.withValues(alpha: 0.55),
                    AppColors.saffron.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
              child: Text(
                'ॐ',
                style: TextStyle(
                  fontSize: orb * 0.58,
                  height: 1.1,
                  color: AppColors.gold,
                  shadows: const [
                    Shadow(color: AppColors.saffron, blurRadius: 24),
                  ],
                ),
              ),
            )
            .animate()
            .scaleXY(
              begin: 0.7,
              end: 1,
              duration: 600.ms,
              curve: Curves.easeOutBack,
            )
            .fadeIn(duration: 400.ms);
    final title = Text(
      context.tr('common.appName', 'Divine App'),
      style: AppTheme.brandTitle.copyWith(
        color: Colors.white,
        fontSize: compact ? 22 : 30,
      ),
    );
    final sub = Text(
      subtitle,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.8),
        fontSize: compact ? 13 : 15,
        fontWeight: FontWeight.w500,
      ),
    );

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AppColors.templeGradient),
      padding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.of(context).padding.top + (compact ? 10 : 4),
        24,
        compact ? 16 : 22,
      ),
      child: compact
          ? Row(
              children: [
                om,
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, sub],
                ),
              ],
            )
          : Column(
              children: [
                om,
                const SizedBox(height: 4),
                title,
                const SizedBox(height: 2),
                sub,
              ],
            ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
  });
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Pressable(
      onTap: onPressed,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.7,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: AppColors.saffronGradient,
            borderRadius: BorderRadius.circular(27),
            boxShadow: [
              BoxShadow(
                color: AppColors.sindoor.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            context.tr('auth.or', 'or'),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Four-colour "G" without bundling an image asset.
/// Debug builds with `DEV_LOGIN=true` only: the local backend's seeded
/// accounts, one per role. Tapping a role fills its email; the password is
/// the one set in the backend's `.env` (`DEMO_USER_PASSWORD`, or
/// `ADMIN_PASSWORD` for the admin).
class _LocalAccounts extends StatelessWidget {
  const _LocalAccounts({
    required this.loading,
    required this.onPick,
    required this.onSignIn,
  });

  final bool loading;
  final ValueChanged<String> onPick;
  final VoidCallback onSignIn;

  static const _accounts = [
    ('Priest', Icons.self_improvement, 'pandit.sharma@divineapp.com'),
    ('Astrologer', Icons.auto_awesome, 'astrologer@divineapp.com'),
    ('Shop owner', Icons.storefront, 'shop@divineapp.com'),
    ('Admin', Icons.admin_panel_settings, 'admin@divineapp.com'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('local_accounts'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.saffron.withValues(alpha: 0.5)),
        color: AppColors.saffron.withValues(alpha: 0.06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Local test accounts (debug only)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            Env.devDemoPassword.isEmpty
                ? 'Pick a role, enter its password from the backend .env, '
                      'then sign in to the local server.'
                : 'Tap a role to sign in to the local server.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (label, icon, email) in _accounts)
                ActionChip(
                  key: Key('local_${label.toLowerCase().replaceAll(' ', '_')}'),
                  avatar: Icon(icon, size: 18),
                  label: Text(label),
                  onPressed: loading ? null : () => onPick(email),
                ),
            ],
          ),
          if (Env.devDemoPassword.isEmpty) ...[
            const SizedBox(height: 4),
            TextButton(
              key: const Key('local_sign_in'),
              onPressed: loading ? null : onSignIn,
              child: const Text('Sign in to local server'),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const SweepGradient(
        colors: [
          Color(0xFF4285F4),
          Color(0xFF34A853),
          Color(0xFFFBBC05),
          Color(0xFFEA4335),
          Color(0xFF4285F4),
        ],
        stops: [0, 0.3, 0.5, 0.75, 1],
      ).createShader(r),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: Colors.white,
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
