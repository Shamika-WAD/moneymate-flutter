// Sync diagnostics: shows exactly what Firestore sees, and lets you force a
// direction when the automatic merge guesses wrong.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../theme.dart';

Future<void> showSyncDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (_) => const _SyncDialog(),
  );
}

class _SyncDialog extends StatefulWidget {
  const _SyncDialog();
  @override
  State<_SyncDialog> createState() => _SyncDialogState();
}

class _SyncDialogState extends State<_SyncDialog> {
  bool _busy = false;
  String? _result;
  bool _error = false;
  CloudInfo? _cloud;
  bool _loadingCloud = false;

  @override
  void initState() {
    super.initState();
    _loadCloud();
  }

  Future<void> _loadCloud() async {
    setState(() => _loadingCloud = true);
    final info = await Store.instance.fetchCloudInfo();
    if (mounted) {
      setState(() {
        _cloud = info;
        _loadingCloud = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action, String okLabel) async {
    final store = Store.instance;
    setState(() {
      _busy = true;
      _result = null;
      _error = false;
    });
    try {
      await action();
      if (!mounted) return;
      if (store.syncStatus == 'error') {
        setState(() {
          _error = true;
          _result = store.syncError ?? 'Unknown error';
        });
      } else {
        setState(() => _result = okLabel);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = true;
          _result = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      await _loadCloud();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final muted = mutedColor(context);
    final dark = isDark(context);

    return Dialog(
      backgroundColor: cardColor(context),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.sync, size: 22, color: kTeal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Cloud sync details',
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
              const SizedBox(height: 6),
              _kv(context, 'Account', store.email.isEmpty ? '—' : store.email),
              _kv(context, 'User ID', store.uid ?? 'not signed in'),
              _kv(context, 'Cloud sync', store.cloudEnabled ? 'on' : 'off'),
              _kv(context, 'Status', _statusLabel(store)),
              _kv(context, 'Last synced', _when(store.lastSyncedAt)),
              _kv(context, 'Local entries', '${store.transactions.length}'),
              _kv(context, 'Document', store.cloudDocPath),
              const SizedBox(height: 12),
              _cloudBlock(context, store),
              if (store.syncStatus == 'error' && store.syncError != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Error',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: kRed)),
                      const SizedBox(height: 4),
                      SelectableText(store.syncError!,
                          style: TextStyle(fontSize: 12, color: kRed)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: store.syncError!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Copied')));
                            },
                            icon: const Icon(Icons.copy, size: 15),
                            label: const Text('Copy error',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      Text(_hintFor(store.syncError!),
                          style: TextStyle(fontSize: 11.5, height: 1.35, color: muted)),
                    ],
                  ),
                ),
              ],
              if (_result != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (_error ? kRed : kGreen).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_result!,
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: _error ? kRed : kGreen,
                          fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 14),
              Text('Force a direction',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: muted)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(store.forcePush,
                                'Uploaded this device to the cloud.'),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: kTeal, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999)),
                        ),
                        child: const Text('Upload',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: kTeal)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(store.forcePull,
                                'Replaced this device with the cloud copy.'),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: kTeal, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999)),
                        ),
                        child: const Text('Download',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: kTeal)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: dark ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Both devices signed into the same account share this document. '
                  'Upload = this device wins. Download = the cloud wins. '
                  'Automatic sync only replaces local data when the cloud copy is '
                  'newer.',
                  style: TextStyle(fontSize: 11.5, height: 1.4, color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Side-by-side: what this device has vs what Firestore has.
  Widget _cloudBlock(BuildContext context, Store store) {
    final muted = mutedColor(context);
    final cloud = _cloud;
    final localCount = store.transactions.length;
    final cloudCount = cloud?.exists == true ? cloud!.count : 0;
    final mismatch = cloud?.exists == true && cloudCount >= 0 && cloudCount != localCount;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark(context) ? kDarkLine.withValues(alpha: 0.35) : kAppBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('THIS DEVICE',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: muted)),
              ),
              Expanded(
                child: Text('CLOUD (account)',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: muted)),
              ),
              SizedBox(
                width: 28,
                height: 28,
                child: _loadingCloud
                    ? const Padding(
                        padding: EdgeInsets.all(6),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        tooltip: 'Refresh',
                        onPressed: _loadCloud,
                        icon: const Icon(Icons.refresh),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _metric(context, '$localCount', 'entries'),
                    _metric(context, store.lastUpdated == null
                        ? '—'
                        : _when(store.lastUpdated!), 'saved'),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (cloud == null)
                      _metric(context, '…', 'checking')
                    else if (cloud.error != null)
                      _metric(context, 'error', 'cannot read')
                    else if (!cloud.exists)
                      _metric(context, 'empty', 'no document yet')
                    else ...[
                      _metric(context,
                          cloud.count < 0 ? '?' : '${cloud.count}', 'entries'),
                      _metric(context, _when(cloud.updatedAt), 'saved'),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (cloud?.error != null) ...[
            const SizedBox(height: 8),
            SelectableText(cloud!.error!,
                style: TextStyle(fontSize: 11, color: kRed, height: 1.3)),
          ],
          if (mismatch) ...[
            const SizedBox(height: 8),
            Text(
              cloudCount > localCount
                  ? 'The cloud has more entries than this device. Tap "Download".'
                  : 'This device has more entries than the cloud. Tap "Upload".',
              style: TextStyle(fontSize: 11.5, color: kAmber, height: 1.3),
            ),
          ],
          if (cloud?.exists == false && localCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Nothing has ever been uploaded from this account. Tap "Upload" '
              'to send this device\'s $localCount entries to the cloud.',
              style: TextStyle(fontSize: 11.5, color: kAmber, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(BuildContext context, String value, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textColor(context))),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(fontSize: 11, color: mutedColor(context))),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(key,
                style: TextStyle(fontSize: 12.5, color: mutedColor(context))),
          ),
          Expanded(
            child: SelectableText(value,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textColor(context))),
          ),
        ],
      ),
    );
  }

  String _statusLabel(Store store) {
    switch (store.syncStatus) {
      case 'syncing':
        return 'syncing…';
      case 'synced':
        return 'synced';
      case 'error':
        return 'error';
      case 'off':
        return 'off';
      default:
        return 'idle (nothing sent yet)';
    }
  }

  String _when(DateTime? d) {
    if (d == null) return 'never';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    return '${diff.inDays} d ago';
  }

  String _hintFor(String error) {
    if (error.contains('permission-denied')) {
      return 'Fix: Firestore → Rules → publish firestore.rules (must allow '
          'request.auth.uid == uid).';
    }
    if (error.contains('NOT_FOUND') || error.contains('not found')) {
      return 'Fix: Firestore database does not exist yet — create it in the '
          'Firebase console (asia-south1, production mode).';
    }
    if (error.contains('unavailable') || error.contains('network')) {
      return 'Fix: device is offline or the request was blocked; check the '
          'connection and try Upload again.';
    }
    if (error.contains('unauthenticated')) {
      return 'Fix: the sign-in expired — sign out and in again.';
    }
    return 'Fix: paste this error if it is not obvious; the document path above '
        'must match users/<your uid>/state/app.';
  }
}
