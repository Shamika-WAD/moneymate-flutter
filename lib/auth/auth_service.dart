import 'package:firebase_auth/firebase_auth.dart';
import 'google_signin.dart';

/// Thin wrapper around FirebaseAuth so the UI never touches it directly.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get user => _auth.currentUser;
  Stream<User?> get changes => _auth.authStateChanges();

  /// Human readable provider: 'google', 'password', ...
  String get providerId {
    final u = _auth.currentUser;
    if (u == null || u.providerData.isEmpty) return 'unknown';
    return u.providerData.first.providerId;
  }

  String get displayName {
    final u = _auth.currentUser;
    if (u == null) return '';
    return (u.displayName?.trim().isNotEmpty ?? false)
        ? u.displayName!.trim()
        : (u.email?.split('@').first ?? 'Friend');
  }

  String get email => _auth.currentUser?.email ?? '';

  // ---------------------------------------------------------------- email/pw
  Future<UserCredential> signInWithEmail(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<UserCredential> registerWithEmail(String email, String password) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Deletes the Firebase account itself.
  /// Throws FirebaseAuthException('requires-recent-login') when the session is
  /// old - in that case the user signs out and in again, then retries.
  Future<void> deleteAccount() async {
    final u = _auth.currentUser;
    if (u == null) return;
    await u.delete();
  }

  Future<void> updateDisplayName(String name) async {
    final u = _auth.currentUser;
    if (u == null) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await u.updateDisplayName(trimmed);
  }

  Future<void> signOut() async {
    try {
      await GoogleSignInService.instance.signOut();
    } catch (_) {
      // native Google session cleanup is best-effort
    }
    await _auth.signOut();
  }
}
