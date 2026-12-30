import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../data/drive_token.dart';
import '../data/store.dart';
import '../screens/root.dart';
import '../theme.dart';
import 'login_screen.dart';

/// Decides what the user sees: login screen, splash, or the app itself.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _loadedUid;
  Future<void>? _loadFuture;

  @override
  void initState() {
    super.initState();
    // When Google sign-in fell back to a full-page redirect, this is where the
    // result - including the Drive access token - becomes available.
    if (kIsWeb) unawaited(_captureRedirectResult());
  }

  Future<void> _captureRedirectResult() async {
    try {
      final credential = await FirebaseAuth.instance.getRedirectResult();
      final oAuth = credential.credential;
      final token = oAuth is OAuthCredential ? oAuth.accessToken : null;
      if (token != null && token.isNotEmpty) {
        DriveToken.cache(token, const Duration(minutes: 55));
        debugPrint('[google] redirect result: Drive token captured');
      }
    } catch (e) {
      debugPrint('[google] redirect result: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthServiceStream.authChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _Splash();
        }
        final user = snapshot.data;
        if (user == null) {
          _loadedUid = null;
          _loadFuture = null;
          return const LoginScreen();
        }
        if (_loadedUid != user.uid) {
          _loadedUid = user.uid;
          final store = Store.instance;
          // Prefill name/email from the account the first time we see this uid.
          store.name = (user.displayName ?? '').trim().isNotEmpty
              ? user.displayName!.trim()
              : (user.email?.split('@').first ?? '');
          store.email = user.email ?? '';
          _loadFuture = store.loadForUser(user.uid);
        }
        return FutureBuilder<void>(
          future: _loadFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const _Splash();
            return const RootScreen();
          },
        );
      },
    );
  }
}

/// Keeps the auth stream in one place so AuthGate stays readable.
class AuthServiceStream {
  static Stream<User?> get authChanges => FirebaseAuth.instance.authStateChanges();
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeal,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('💰', style: TextStyle(fontSize: 52)),
            const SizedBox(height: 12),
            const Text('MoneyMate',
                style: TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 22),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.9)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
