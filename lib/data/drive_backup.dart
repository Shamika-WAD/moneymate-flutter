// Google Drive backup / restore — stores one JSON file in the app's private
// Drive folder (appDataFolder), so the user never sees it in "My Drive" and no
// other app can read it.
//
// Requires in Google Cloud (same project as Firebase):
//   1. APIs & Services -> Library -> Google Drive API -> Enable
//   2. OAuth consent screen -> Data access -> add scope
//      .../auth/drive.appdata
//   3. On Android: the release/debug SHA-1 registered (already needed for Google
//      sign-in).
//
// Web   : the Drive scope is requested during the Google sign-in popup, so the
//         token is already in DriveToken. If it expired, the user signs out/in
//         once and it works again (the dialog explains this).
// Mobile: the token is requested on demand via google_sign_in's
//         authorizationClient.

import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/google_signin.dart';
import 'drive_token.dart';
import 'store.dart';

/// Thrown when the app has no usable Google token and the user must sign in again.
class DriveAuthRequired implements Exception {
  const DriveAuthRequired();
  @override
  String toString() => 'Drive access expired — sign in with Google again.';
}

/// Thrown when the user cancelled the Google account picker.
class DriveCancelled implements Exception {
  const DriveCancelled();
  @override
  String toString() => 'Cancelled.';
}

class DriveBackup {
  DriveBackup._();
  static final DriveBackup instance = DriveBackup._();

  static const String fileName = 'moneymate-backup.json';
  static const List<String> scopes = <String>[
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  String get _prefsKey => 'moneymate.drive.lastBackup.${Store.instance.uid ?? 'local'}';

  // ───────────────────────────────────────────────────────────── token
  Future<String> _token() async {
    if (kIsWeb) return _webToken();

    // Android / iOS
    final gsi = GoogleSignIn.instance;
    await GoogleSignInService.instance.ensureInitialized();
    final GoogleSignInAccount account;
    try {
      account = await gsi.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw const DriveCancelled();
      rethrow;
    }
    final authorization =
        await account.authorizationClient.authorizeScopes(scopes);
    final token = authorization.accessToken;
    if (token.isEmpty) throw const DriveAuthRequired();
    return token;
  }

  /// Web: reuse the token captured at sign-in; if it has expired, ask Google
  /// again with a popup (the user pressed a button, so browsers allow it).
  Future<String> _webToken() async {
    final cached = DriveToken.token;
    if (cached != null) return cached;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw const DriveAuthRequired();

    try {
      final credential = await user.reauthenticateWithPopup(
        GoogleAuthProvider()..addScope(kDriveScope),
      );
      final oAuth = credential.credential;
      final token = oAuth is OAuthCredential ? oAuth.accessToken : null;
      if (token == null || token.isEmpty) throw const DriveAuthRequired();
      DriveToken.cache(token, const Duration(minutes: 55));
      return token;
    } on FirebaseAuthException catch (e) {
      const blocked = <String>{
        'popup-blocked',
        'popup-closed-by-user',
        'cancelled-popup-request',
      };
      if (blocked.contains(e.code)) throw const DriveAuthRequired();
      rethrow;
    }
  }

  Future<drive.DriveApi> _api() async {
    final token = await _token();
    return drive.DriveApi(_BearerClient(token));
  }

  // ───────────────────────────────────────────────────────────── backup
  /// Uploads the whole app state. Returns when it was saved.
  Future<DateTime> backupNow() async {
    final store = Store.instance;
    final api = await _api();

    final payload = <String, dynamic>{
      'app': 'moneymate',
      'format': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'email': store.email,
      'currency': store.currency,
      'state': store.toJson(),
    };
    final bytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(payload));

    final existing = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
      $fields: 'files(id,name,modifiedTime)',
    );

    final media = drive.Media(Stream<List<int>>.value(bytes), bytes.length);
    final found = existing.files;
    if (found != null && found.isNotEmpty && found.first.id != null) {
      await api.files.update(drive.File(), found.first.id!,
          uploadMedia: media);
    } else {
      final file = drive.File()
        ..name = fileName
        ..parents = <String>['appDataFolder'];
      await api.files.create(file, uploadMedia: media);
    }

    final now = DateTime.now();
    await setLastBackup(now);
    return now;
  }

  /// Downloads the newest backup and applies it. Returns the backup's timestamp.
  Future<DateTime> restoreLatest() async {
    final api = await _api();
    final listing = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
      $fields: 'files(id,name,modifiedTime)',
    );
    final files = listing.files;
    if (files == null || files.isEmpty || files.first.id == null) {
      throw StateError('No MoneyMate backup found in this Google account.');
    }

    final media = await api.files.get(
      files.first.id!,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }
    final text = utf8.decode(chunks);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('The backup file is not readable.');
    }

    final state = decoded['state'];
    final Map<String, dynamic> data =
        state is Map<String, dynamic> ? state : decoded;

    Store.instance.restoreJson(data);
    await Store.instance.save();
    if (Store.instance.cloudEnabled) {
      unawaited(Store.instance.pushToCloud());
    }

    final stamp = DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
        DateTime.now();
    return stamp;
  }

  /// Metadata of the remote file, or null when there is none.
  Future<DateTime?> remoteBackupTime() async {
    try {
      final api = await _api();
      final listing = await api.files.list(
        spaces: 'appDataFolder',
        q: "name = '$fileName' and trashed = false",
        $fields: 'files(id,name,modifiedTime)',
      );
      final files = listing.files;
      if (files == null || files.isEmpty) return null;
      return DateTime.tryParse(files.first.modifiedTime?.toIso8601String() ?? '');
    } catch (_) {
      return null;
    }
  }

  // ───────────────────────────────────────────────────── last-backup time
  Future<DateTime?> lastBackup() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> setLastBackup(DateTime when) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, when.toIso8601String());
  }
}

/// http client that adds the OAuth bearer token to every request.
class _BearerClient extends http.BaseClient {
  _BearerClient(this._token);
  final String _token;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_token';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}

/// Convenience used by the login screen: keeps the web Drive token in sync with
/// the Firebase user we just signed in.
void cacheDriveTokenFrom(UserCredential credential) {
  final oAuth = credential.credential;
  final accessToken = oAuth is OAuthCredential ? oAuth.accessToken : null;
  if (accessToken != null) {
    DriveToken.cache(accessToken, const Duration(minutes: 55));
  }
}
