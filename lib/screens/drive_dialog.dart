// Google Drive backup / restore dialog.
//
// Kept in its own file so it can be dropped in without touching dialogs.dart.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/drive_backup.dart';
import '../data/drive_token.dart';
import '../data/store.dart';
import '../theme.dart';

Future<void> showDriveBackupDialog(BuildContext context) async {
  final store = Store.instance;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _DriveDialog(store: store),
  );
}

class _DriveDialog extends StatefulWidget {
  const _DriveDialog({required this.store});
  final Store store;

  @override
  State<_DriveDialog> createState() => _DriveDialogState();
}

class _DriveDialogState extends State<_DriveDialog> {
  bool _busy = false;
  String? _message;
  bool _error = false;
  DateTime? _last;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<void> _loadLast() async {
    final when = await DriveBackup.instance.lastBackup();
    if (mounted) setState(() => _last = when);
  }

  Future<void> _backup() async {
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      final when = await DriveBackup.instance.backupNow();
      if (!mounted) return;
      setState(() {
        _last = when;
        _message = 'Backed up to your Google Drive.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _message = _explain(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restore from Drive?'),
        content: const Text(
            'This replaces everything on this device with the backup from your '
            'Google Drive. Export a file backup first if you are not sure.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Restore', style: TextStyle(color: kTeal, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      final stamp = await DriveBackup.instance.restoreLatest();
      if (!mounted) return;
      setState(() => _message = 'Restored the backup from ${_fmt(stamp)}.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _message = _explain(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _explain(Object e) {
    if (e is DriveAuthRequired) {
      return 'Google access expired. Sign out and back in with Google, then try again.';
    }
    if (e is DriveCancelled) return 'Cancelled.';
    final text = e.toString();
    if (text.contains('accessNotConfigured') || text.contains('has not been used in project')) {
      return 'The Google Drive API is not enabled for this project yet (Google Cloud -> '
          'APIs & Services -> Library -> Google Drive API -> Enable).';
    }
    if (text.contains('insufficientPermissions') || text.contains('ACCESS_TOKEN_SCOPE_INSUFFICIENT')) {
      return 'This Google account did not grant Drive access. Sign out, sign in with '
          'Google again and tick the Drive permission.';
    }
    return text.length > 240 ? '${text.substring(0, 240)}…' : text;
  }

  String _fmt(DateTime d) {
    final local = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final muted = mutedColor(context);
    final needsSignIn = kIsWeb && !DriveToken.hasFresh;

    return Dialog(
      backgroundColor: cardColor(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.add_to_drive, size: 24, color: kTeal),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Google Drive backup',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: textColor(context))),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Saves one private file to your own Google Drive (app data folder — '
              'invisible in My Drive, readable only by MoneyMate).',
              style: TextStyle(fontSize: 13, color: muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark(context) ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.history, size: 18, color: muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _last == null
                          ? 'No backup from this device yet.'
                          : 'Last backup: ${_fmt(_last!)}',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ),
                ],
              ),
            ),
            if (needsSignIn) ...[
              const SizedBox(height: 10),
              Text(
                'Tip: your Google token expired. Sign out and use “Continue with '
                'Google” again to renew Drive access.',
                style: TextStyle(fontSize: 12, color: kAmber, height: 1.35),
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_error ? kRed : kGreen).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(_message!,
                    style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: _error ? kRed : kGreen,
                        fontWeight: FontWeight.w600)),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: _busy ? null : _backup,
                      style: FilledButton.styleFrom(backgroundColor: kTeal),
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Back up now',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _busy ? null : _restore,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: kTeal, width: 1.6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999)),
                      ),
                      child: const Text('Restore',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: kTeal)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: Text('Also keeps syncing automatically while signed in.',
                  style: TextStyle(fontSize: 11, color: muted)),
            ),
          ],
        ),
      ),
    );
  }
}
