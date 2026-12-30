// Holds the Google OAuth access token used for Drive backup.
//
// On web the token comes from the Google sign-in popup (the Drive scope is
// requested at sign-in time, see auth/google_signin.dart). On Android/iOS the
// token is fetched on demand from google_sign_in's authorization client, so this
// cache is only used on web.
//
// Google access tokens live ~60 minutes; we expire slightly early to be safe.

class DriveToken {
  DriveToken._();

  static String? _token;
  static DateTime? _expiresAt;

  static const Duration _safety = Duration(minutes: 5);

  /// True when a token exists and has not expired.
  static bool get hasFresh {
    final t = _token;
    final e = _expiresAt;
    if (t == null || e == null) return false;
    return DateTime.now().isBefore(e.subtract(_safety));
  }

  static String? get token => hasFresh ? _token : null;

  static void cache(String? accessToken, Duration validFor) {
    if (accessToken == null || accessToken.isEmpty) return;
    _token = accessToken;
    _expiresAt = DateTime.now().add(validFor);
  }

  static void clear() {
    _token = null;
    _expiresAt = null;
  }
}
