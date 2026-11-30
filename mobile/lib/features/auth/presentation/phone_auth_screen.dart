import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../application/auth_controller.dart';
import '../data/identity_gateway.dart';
import '../domain/app_user.dart';

/// What the login screen passes when opening phone sign-in.
class PhoneAuthArgs {
  const PhoneAuthArgs({this.isRegister = false, this.role, this.name});

  /// Sign-up: [role] and [name] are sent with the first backend sync.
  final bool isRegister;
  final UserRole? role;
  final String? name;
}

/// Phone number → SMS OTP sign-in via `FirebaseAuth.verifyPhoneNumber`
/// (the web's phone tab in `AuthScreen.js`). Handles Android auto-retrieval,
/// resend with a cooldown, timeouts and errors. When the backend sync
/// succeeds, the router sends the user to their role's home.
class PhoneAuthScreen extends ConsumerStatefulWidget {
  const PhoneAuthScreen({
    super.key,
    this.args = const PhoneAuthArgs(),
    this.resendCooldown = const Duration(seconds: 30),
  });

  final PhoneAuthArgs args;
  final Duration resendCooldown;

  @override
  ConsumerState<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends ConsumerState<PhoneAuthScreen> {
  final _countryCode = TextEditingController(text: '+91');
  final _phone = TextEditingController();
  final _otp = TextEditingController();

  StreamSubscription<PhoneVerificationEvent>? _sub;
  String? _phoneE164;
  String? _verificationId;
  int? _resendToken;
  bool _sending = false;
  bool _verifying = false;
  bool _autoDetecting = false;
  int _cooldownLeft = 0;
  Timer? _cooldownTimer;
  String? _phoneError;

  bool get _codeSent => _verificationId != null;

  @override
  void dispose() {
    _sub?.cancel();
    _cooldownTimer?.cancel();
    _countryCode.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownLeft = widget.resendCooldown.inSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldownLeft--);
      if (_cooldownLeft <= 0) t.cancel();
    });
  }

  Future<void> _send({bool resend = false}) async {
    final e164 = resend
        ? _phoneE164
        : toE164(_countryCode.text, _phone.text.trim());
    if (e164 == null) {
      setState(() => _phoneError = 'Enter a valid mobile number');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _phoneError = null;
      _phoneE164 = e164;
      _sending = true;
    });
    unawaited(_sub?.cancel());
    _sub = ref
        .read(identityGatewayProvider)
        .verifyPhone(e164, resendToken: resend ? _resendToken : null)
        .listen(_onEvent);
  }

  void _onEvent(PhoneVerificationEvent e) {
    if (!mounted) return;
    switch (e) {
      case PhoneCodeSentEvent(:final verificationId, :final resendToken):
        setState(() {
          _verificationId = verificationId;
          _resendToken = resendToken;
          _sending = false;
          _autoDetecting = true;
          _otp.clear();
        });
        _startCooldown();
        showSnack(context, 'OTP sent to $_phoneE164');
      case PhoneAutoVerifiedEvent(:final identity):
        setState(() {
          _sending = false;
          _autoDetecting = false;
        });
        showSnack(context, 'Phone verified automatically');
        _complete(identity);
      case PhoneAutoRetrievalTimeoutEvent(:final verificationId):
        setState(() {
          _verificationId ??= verificationId;
          _autoDetecting = false;
        });
      case PhoneVerificationFailedEvent(:final code, :final message):
        setState(() {
          _sending = false;
          _autoDetecting = false;
        });
        showSnack(context, phoneErrorMessage(code, message), error: true);
    }
  }

  Future<void> _verify() async {
    final code = _otp.text.trim();
    if (code.length != 6) {
      showSnack(context, 'Enter the 6-digit OTP', error: true);
      return;
    }
    setState(() => _verifying = true);
    try {
      final identity = await ref
          .read(identityGatewayProvider)
          .confirmSmsCode(_verificationId!, code);
      await _complete(identity);
    } catch (e) {
      if (mounted) showSnack(context, friendlyAuthError(e), error: true);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _complete(AuthIdentity identity) async {
    // Stop listening for further events (e.g. a late auto-retrieval).
    // Not awaited: a pending platform verification may never "finish".
    unawaited(_sub?.cancel());
    _sub = null;
    final args = widget.args;
    await ref.read(authControllerProvider.notifier).completePhoneSignIn(
          identity,
          role: args.isRegister ? args.role : null,
          name: args.isRegister ? args.name : null,
        );
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      showSnack(context, friendlyAuthError(state.error!), error: true);
      _changeNumber();
    }
    // On success the router redirects away from /login/phone.
  }

  void _changeNumber() {
    _sub?.cancel();
    _cooldownTimer?.cancel();
    setState(() {
      _verificationId = null;
      _resendToken = null;
      _cooldownLeft = 0;
      _autoDetecting = false;
      _otp.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final syncing = ref.watch(authControllerProvider).isLoading;
    final busy = _sending || _verifying || syncing;

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        title: Text(
          widget.args.isRegister
              ? context.tr('auth.register', 'Register')
              : context.tr('auth.loginWithPhone', 'Login with Phone'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.phone_android,
                    size: 56,
                    color: AppColors.saffron,
                  ),
                  const SizedBox(height: 16),
                  if (!_codeSent) ..._phoneStep(busy) else ..._otpStep(busy),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _phoneStep(bool busy) => [
        Text(
          'We will send a 6-digit OTP to your mobile number.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 84,
              child: TextField(
                key: const Key('country_code_field'),
                controller: _countryCode,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(labelText: 'Code'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('phone_field'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                  LengthLimitingTextInputFormatter(14),
                ],
                decoration: InputDecoration(
                  labelText: context.tr('auth.phone', 'Phone'),
                  hintText: '98765 43210',
                  errorText: _phoneError,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                onSubmitted: (_) => busy ? null : _send(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('send_otp_button'),
          onPressed: busy ? null : _send,
          child: _sending
              ? const _Spinner()
              : Text(context.tr('auth.sendOtp', 'Send OTP')),
        ),
      ];

  List<Widget> _otpStep(bool busy) => [
        Text(
          'Enter the OTP sent to $_phoneE164',
          key: const Key('otp_sent_text'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_autoDetecting)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Waiting to detect the SMS automatically…',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('otp_field'),
          controller: _otp,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 10,
            fontWeight: FontWeight.w700,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(hintText: '······'),
          onSubmitted: (_) => busy ? null : _verify(),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('verify_otp_button'),
          onPressed: busy ? null : _verify,
          child: _verifying || ref.watch(authControllerProvider).isLoading
              ? const _Spinner()
              : Text(context.tr('auth.verifyOtp', 'Verify OTP')),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              key: const Key('change_number_button'),
              onPressed: busy ? null : _changeNumber,
              child: const Text('Change number'),
            ),
            TextButton(
              key: const Key('resend_otp_button'),
              onPressed:
                  busy || _cooldownLeft > 0 ? null : () => _send(resend: true),
              child: Text(
                _cooldownLeft > 0
                    ? 'Resend OTP in ${_cooldownLeft}s'
                    : 'Resend OTP',
              ),
            ),
          ],
        ),
      ];
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 22,
        width: 22,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
}
