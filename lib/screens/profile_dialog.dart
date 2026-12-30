// "Your profile" popup — everything about the signed-in account in one place.
//
// The email is taken from the Firebase account (i.e. from the Google / email
// sign-in) and is shown read-only, so it can never drift from the real account.
// The display name is editable and is written to both Firebase Auth and the
// local store.

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../data/store.dart';
import '../theme.dart';
import 'dialogs.dart';

Future<void> showAccountDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (_) => const _AccountDialog(),
  );
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog();
  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  late final TextEditingController _nameCtrl;
  late final String _email;
  late final String _provider;
  bool _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    final store = Store.instance;
    final auth = AuthService.instance;
    // Prefer what Firebase knows; fall back to whatever the store cached.
    _email = auth.email.isNotEmpty ? auth.email : store.email;
    _provider = auth.providerId;
    final authName = AuthService.instance.user == null
        ? ''
        : AuthService.instance.displayName;
    final name = store.name.isNotEmpty
        ? store.name
        : (authName.isNotEmpty
            ? authName
            : (_email.contains('@') ? _email.split('@').first : ''));
    _nameCtrl = TextEditingController(text: name);
    // Keep the store in step with the account (first run after signing in).
    if (store.email != _email) store.email = _email;
    if (store.name.isEmpty && name.isNotEmpty) store.name = name;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  bool get _isGoogle => _provider == 'google.com';

  String get _providerLabel =>
      _isGoogle ? 'Signed in with Google' : 'Signed in with email & password';

  Future<void> _save() async {
    final store = Store.instance;
    setState(() {
      _busy = true;
      _note = null;
    });
    final name = _nameCtrl.text.trim();
    try {
      if (name.isNotEmpty) {
        await AuthService.instance.updateDisplayName(name);
        store.update(() => store.name = name);
      }
      if (mounted) setState(() => _note = 'Saved');
    } catch (e) {
      if (mounted) setState(() => _note = 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    Navigator.pop(context);
    await showSignOutDialog(context);
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
            'This removes your transactions, your cloud copy and the sign-in '
            'account itself. You cannot undo this.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete everything',
                style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final store = Store.instance;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      store.deleteAllData();
      await store.pushToCloud();
      await AuthService.instance.deleteAccount();
      await AuthService.instance.signOut();
      store.clearSession();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      final text = e.toString();
      messenger.showSnackBar(SnackBar(
        content: Text(text.contains('requires-recent-login')
            ? 'For security, sign out and sign in again, then delete the account.'
            : 'Could not delete the account: $text'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final initial = _initial(_nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : _email);
    final dark = isDark(context);

    return Dialog(
      backgroundColor: cardColor(context),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── header ────────────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                  ),
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 20, color: Colors.white),
                      ),
                    ),
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.55), width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(initial,
                          style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ),
                    const SizedBox(height: 12),
                    Text(_nameCtrl.text.trim().isEmpty ? 'MoneyMate user' : _nameCtrl.text.trim(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(_email.isEmpty ? 'No email on this account' : _email,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.9))),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_isGoogle ? Icons.g_mobiledata : Icons.mail_outline,
                              size: 18, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(_providerLabel,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── body ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(context, 'YOUR NAME'),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'e.g. Shamika',
                        prefixIcon: const Icon(Icons.person_outline, size: 20),
                        filled: true,
                        fillColor: dark ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _label(context, 'EMAIL'),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: dark ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline, size: 18, color: mutedColor(context)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _email.isEmpty ? '—' : _email,
                              style: TextStyle(
                                  fontSize: 14.5, color: textColor(context)),
                            ),
                          ),
                          Icon(_isGoogle ? Icons.g_mobiledata : Icons.verified_user_outlined,
                              size: 20, color: kTeal),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isGoogle
                          ? 'Taken automatically from your Google account.'
                          : 'Taken from the email you signed up with.',
                      style: TextStyle(fontSize: 11.5, color: mutedColor(context)),
                    ),
                    const SizedBox(height: 16),
                    _label(context, 'SYNC'),
                    const SizedBox(height: 7),
                    Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          color: dark ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              store.syncStatus == 'error'
                                  ? Icons.error_outline
                                  : Icons.cloud_done_outlined,
                              size: 19,
                              color: store.syncStatus == 'error' ? kRed : kTeal,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _syncText(store),
                                style: TextStyle(
                                    fontSize: 12.5, color: textColor(context)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_note != null) ...[
                      const SizedBox(height: 12),
                      Text(_note!,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _note == 'Saved' ? kGreen : kRed)),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton(
                              onPressed: _busy ? null : _save,
                              style: FilledButton.styleFrom(backgroundColor: kTeal),
                              child: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Text('Save changes',
                                      style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: _busy ? null : _signOut,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: kTeal, width: 1.6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999)),
                              ),
                              child: const Text('Sign out',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, color: kTeal)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: _busy ? null : _deleteAccount,
                        child: const Text('Delete my account',
                            style: TextStyle(
                                fontSize: 12.5,
                                color: kRed,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// First character, safely (works for non-latin names too).
  String _initial(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  String _syncText(Store store) {
    if (!store.cloudEnabled) return 'Cloud sync is off — this device only';
    switch (store.syncStatus) {
      case 'error':
        return 'Sync problem — tap to see the details';
      case 'syncing':
        return 'Syncing…';
      case 'synced':
        return store.lastSyncedAt == null
            ? 'All changes saved'
            : 'All changes saved · ${_time(store.lastSyncedAt!)}';
      default:
        return 'Cloud sync on · tap for details';
    }
  }

  String _time(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    return '${diff.inDays} d ago';
  }

  Widget _label(BuildContext context, String text) => Text(text,
      style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: mutedColor(context)));
}
