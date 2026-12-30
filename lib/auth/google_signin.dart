// ─────────────────────────────────────────────────────────────────────────────
// Google Sign-In  (v4 — Drive backup)
//
// v4 adds two things over v2/v3:
//  * the Google Drive app-data scope is requested during the web sign-in popup,
//    and the resulting OAuth access token is cached in DriveToken so
//    "Back up to Google Drive" works without a second consent prompt;
//  * ensureInitialized() is public, so the Drive service can reuse the single
//    google_sign_in 7.x initialize() call.
//
// Google's plugin changed its API in v7. Pick the block that matches the version
// you actually have installed (`flutter pub deps`):
//   google_sign_in 7.x  ->  BLOCK A (active below)
//   google_sign_in 6.x  ->  BLOCK B (commented at the bottom)
//
// Checked against google_sign_in 7.2.x docs:
//  * 7.x requires `await GoogleSignIn.instance.initialize()` exactly once before
//    any other call — handled by `_initializing`.
//  * On Android, no ids are needed in Dart when google-services.json contains a
//    web OAuth client (client_type: 3), created automatically when you enable the
//    Google provider in Firebase.
//  * On web, 7.x does NOT support authenticate(); user-initiated sign-in must use
//    a button rendered by Google's SDK. The web path below therefore lets Firebase
//    run the flow instead.
//  * If the browser blocks the popup (Edge tracking prevention, InPrivate,
//    popup blockers) we fall back to a full-page redirect, which nothing blocks.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/drive_token.dart';

class GoogleSignInService {
  GoogleSignInService._();
  static final GoogleSignInService instance = GoogleSignInService._();

  /// google_sign_in 7.x requires initialize() exactly once per app run.
  Future<void>? _initializing;

  /// Safe to call many times; the underlying initialize() runs once.
  Future<void> ensureInitialized() async {
    if (kIsWeb) return;
    await (_initializing ??= GoogleSignIn.instance.initialize());
  }

  /// Returns null if the user cancelled, or if we handed off to a full-page
  /// redirect (then the sign-in completes via authStateChanges()).
  Future<UserCredential?> signIn() async {
    return kIsWeb ? _signInWeb() : _signInNative();
  }

  // ── Web: Firebase flow, with a redirect fallback if the popup is blocked ───
  Future<UserCredential?> _signInWeb() async {
    final auth = FirebaseAuth.instance;
    final provider = GoogleAuthProvider()..addScope(kDriveScope);
    try {
      final credential = await auth.signInWithPopup(provider);
      _cacheDriveToken(credential);
      return credential;
    } on FirebaseAuthException catch (e) {
      const blocked = <String>{
        'popup-blocked',
        'popup-closed-by-user',
        'cancelled-popup-request',
        'internal-error',
      };
      if (!blocked.contains(e.code)) rethrow;
      debugPrint('[google] popup failed (${e.code}) -> falling back to redirect');
      await auth.signInWithRedirect(provider);
      return null; // page navigates away; AuthGate finishes the sign-in on return
    }
  }

  // ── Android / iOS: native account picker (google_sign_in 7.x) ─────────────
  Future<UserCredential?> _signInNative() async {
    final gsi = GoogleSignIn.instance;
    await ensureInitialized();

    final GoogleSignInAccount account;
    try {
      account = await gsi.authenticate();
    } on GoogleSignInException catch (e) {
      // IMPORTANT: do not swallow 'canceled'. On Android, the Credential Manager
      // reports *configuration* problems (wrong or missing SHA-1, no web OAuth
      // client in google-services.json, no Play Services) as 'canceled' too, so
      // returning null here made a real failure look like "nothing happened".
      // Re-throwing puts the code in the login screen's error box.
      throw FirebaseAuthException(
        code: 'google-signin-failed',
        message: 'Google sign-in did not complete ($e). If you did not cancel: '
            'the SHA-1 fingerprint of THIS build is not registered in Firebase, '
            'or google-services.json has no web OAuth client (client_type 3).',
      );
    }

    final String? idToken = account.authentication.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'missing-google-id-token',
        message: 'Google did not return an ID token. Check the SHA-1 fingerprint '
            'in Firebase console -> Project settings -> Your apps -> Android.',
      );
    }
    return FirebaseAuth.instance
        .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  }

  Future<void> signOut() async {
    DriveToken.clear();
    if (kIsWeb) return; // Firebase signOut is enough on web
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      // ignore - user may not have a cached Google session
    }
  }

  void _cacheDriveToken(UserCredential credential) {
    final oAuth = credential.credential;
    final accessToken = oAuth is OAuthCredential ? oAuth.accessToken : null;
    DriveToken.cache(accessToken, const Duration(minutes: 55));
  }
}

/// The Drive scope is defined here so both the sign-in and the backup service
/// use exactly the same string.
const String kDriveScope = 'https://www.googleapis.com/auth/drive.appdata';

// ── BLOCK B — google_sign_in 6.x (only if pubspec pins 6.x) ─────────────────
//
// final googleUser = await GoogleSignIn(scopes: ['email']).signIn();
// if (googleUser == null) return null;                       // cancelled
// final gAuth = await googleUser.authentication;
// final credential = GoogleAuthProvider.credential(
//   accessToken: gAuth.accessToken,
//   idToken: gAuth.idToken,
// );
// return FirebaseAuth.instance.signInWithCredential(credential);
//
// and for signOut():
//   await GoogleSignIn().signOut();
