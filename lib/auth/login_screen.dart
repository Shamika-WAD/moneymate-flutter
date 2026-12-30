import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'auth_service.dart';
import 'google_signin.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isRegister = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _friendly(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'That email address does not look right.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email or password is incorrect.';
        case 'email-already-in-use':
          return 'An account already exists for that email. Try signing in.';
        case 'weak-password':
          return 'Password is too weak — use at least 6 characters.';
        case 'too-many-requests':
          return 'Too many attempts. Wait a minute and try again.';
        case 'network-request-failed':
          return 'No connection. Check your internet and retry.';
        case 'operation-not-allowed':
          return 'This sign-in method is not enabled in Firebase console.';
        default:
          // expose the raw code: popup-blocked, unauthorized-domain,
          // invalid-api-key, internal-error, ...
          return '${e.code}${e.message == null ? '' : ' — ${e.message}'}';
      }
    }
    return e.toString();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      // AuthGate's StreamBuilder takes over from here.
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await GoogleSignInService.instance.signIn();
      if (cred == null) {
        // user closed the Google sheet
        if (mounted) setState(() => _busy = false);
        return;
      }
    } catch (e) {
      debugPrint('[google] sign-in failed: $e');
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Type your email first, then tap "Forgot password".');
      return;
    }
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Password reset link sent to $email')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Scaffold(
      backgroundColor: dark ? kDarkBg : kAppBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        gradient: kTealGradient,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                              color: kTealDeep.withValues(alpha: 0.35),
                              blurRadius: 22,
                              offset: const Offset(0, 10)),
                        ],
                      ),
                      child: const Center(
                          child: Text('💰', style: TextStyle(fontSize: 36))),
                    ),
                    const SizedBox(height: 14),
                    Text('MoneyMate',
                        style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            color: textColor(context))),
                    const SizedBox(height: 4),
                    Text(
                      _isRegister
                          ? 'Create your account — your data stays yours.'
                          : 'Sign in to see your expenses on every device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: mutedColor(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardColor(context),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [softShadow(context)],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.mail_outline, size: 20),
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.isEmpty) return 'Enter your email';
                          if (!t.contains('@') || !t.contains('.')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        enabled: !_busy,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline, size: 20),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 20),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) {
                          if ((v ?? '').isEmpty) return 'Enter your password';
                          if (_isRegister && v!.length < 6) return 'At least 6 characters';
                          return null;
                        },
                        onFieldSubmitted: (_) => _run(() => _isRegister
                            ? AuthService.instance.registerWithEmail(_emailCtrl.text, _passCtrl.text)
                            : AuthService.instance.signInWithEmail(_emailCtrl.text, _passCtrl.text)),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: kRed.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_error!,
                              style: const TextStyle(fontSize: 12.5, color: kRed)),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: _busy ? null : kTealGradient,
                            color: _busy ? lineColor(context) : null,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: TextButton(
                            onPressed: _busy
                                ? null
                                : () => _run(() => _isRegister
                                    ? AuthService.instance
                                        .registerWithEmail(_emailCtrl.text, _passCtrl.text)
                                    : AuthService.instance
                                        .signInWithEmail(_emailCtrl.text, _passCtrl.text)),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999)),
                            ),
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.2, color: Colors.white))
                                : Text(_isRegister ? 'Create account' : 'Sign in',
                                    style: const TextStyle(
                                        fontSize: 16, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                      if (!_isRegister)
                        TextButton(
                          onPressed: _busy ? null : _forgot,
                          child: const Text('Forgot password?',
                              style: TextStyle(fontSize: 13, color: kTeal)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: Divider(color: lineColor(context))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text('or',
                        style: TextStyle(fontSize: 12.5, color: mutedColor(context))),
                  ),
                  Expanded(child: Divider(color: lineColor(context))),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _google,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: cardColor(context),
                    side: BorderSide(color: lineColor(context)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  icon: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: Center(
                      child: Text('G',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF4285F4))),
                    ),
                  ),
                  label: Text('Continue with Google',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textColor(context))),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _isRegister = !_isRegister;
                            _error = null;
                          }),
                  child: Text(
                    _isRegister
                        ? 'Already have an account? Sign in'
                        : "New here? Create an account",
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600, color: kTeal),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Your transactions are stored in your own Firebase account.\n'
                  'No ads, no tracking, no third parties.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, height: 1.5, color: mutedColor(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
