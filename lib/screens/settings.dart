import 'dart:async';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../sheets/widget_sheet.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dialogs.dart';
import 'profile_dialog.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
          children: [
            const PageTitle('Settings'),
            const SizedBox(height: 14),

            // ── account header ───────────────────────────────────────────
            GestureDetector(
              onTap: () => showAccountDialog(context),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor(context),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [softShadow(context)],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: isDark(context) ? kDarkLine : kLightLine,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.person_outline,
                          size: 30, color: mutedColor(context)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(store.name.isEmpty ? 'Add your name' : store.name,
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: textColor(context))),
                          Text(store.email.isEmpty ? 'Tap to edit' : store.email,
                              style: TextStyle(
                                  fontSize: 13.5, color: mutedColor(context))),
                          const SizedBox(height: 2),
                          Text(_syncLabel(store),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: _syncColor(context, store))),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 20, color: mutedColor(context)),
                  ],
                ),
              ),
            ),

            // ── money ───────────────────────────────────────────────────
            _section(context, 'MONEY'),
            _card(context, [
              _row(context, Icons.account_balance_wallet_outlined, 'Monthly Budget',
                  trailing: store.money(store.budget),
                  onTap: () => showBudgetDialog(context)),
              DividerLine(),
              _row(context, Icons.layers_outlined, 'Manage Categories',
                  trailing: '${store.categories.length}',
                  onTap: () => showCategoriesDialog(context)),
              DividerLine(),
              _row(context, Icons.paid_outlined, 'Currency',
                  trailing: store.currency == 'LKR'
                      ? 'LKR (Sri Lankan Rupee)'
                      : store.currency,
                  onTap: () => showCurrencyDialog(context)),
              DividerLine(),
              _switchRow(context, Icons.toll_outlined, 'Round amounts to whole rupees',
                  store.roundAmounts,
                  (v) => store.update(() => store.roundAmounts = v)),
            ]),

            // ── appearance ──────────────────────────────────────────────
            _section(context, 'APPEARANCE & ALERTS'),
            _card(context, [
              _switchRow(context, Icons.dark_mode_outlined, 'Dark mode', store.darkMode,
                  (v) => store.update(() => store.darkMode = v)),
              DividerLine(),
              _switchRow(context, Icons.notifications_none, 'Notifications',
                  store.notifications,
                  (v) => store.update(() => store.notifications = v)),
              DividerLine(),
              _row(context, Icons.language, 'Language',
                  trailing: store.language, onTap: () => showLanguageDialog(context)),
              DividerLine(),
              _row(context, Icons.widgets_outlined, 'Home screen widget',
                  onTap: () => showWidgetSheet(context)),
            ]),

            // ── backup & sync ───────────────────────────────────────────
            _section(context, 'BACKUP & SYNC'),
            _syncCard(context, store),

            // ── local backup file ───────────────────────────────────────
            _section(context, 'OFFLINE BACKUP FILE'),
            _card(context, [
              _row(context, Icons.file_download_outlined, 'Export / import a file',
                  trailing: 'No account needed',
                  onTap: () => showBackupDialog(context)),
            ]),

            // ── security ────────────────────────────────────────────────
            _section(context, 'SECURITY'),
            _card(context, [
              _row(context, Icons.lock_outline, 'App PIN lock',
                  trailing: store.pin == null ? 'Off' : 'On',
                  onTap: () => showPinDialog(context)),
            ]),

            // ── about ───────────────────────────────────────────────────
            _section(context, 'ABOUT'),
            _card(context, [
              _row(context, Icons.dataset_outlined, 'Your data',
                  trailing:
                      '${store.transactions.length} entries · ${store.categories.length} categories'),
              DividerLine(),
              _row(context, Icons.privacy_tip_outlined, 'Privacy policy',
                  onTap: () => _privacy(context)),
              DividerLine(),
              _row(context, Icons.help_outline, 'Help & support',
                  onTap: () => showHelpDialog(context)),
              DividerLine(),
              _row(context, Icons.info_outline, 'About MoneyMate',
                  trailing: 'v1.0.0', onTap: () => showAboutAppDialog(context)),
            ]),

            const SizedBox(height: 14),
            Center(
              child: Text('MoneyMate · Made in Sri Lanka',
                  style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────── helpers

  String _syncLabel(Store store) {
    switch (store.syncStatus) {
      case 'syncing':
        return 'Syncing…';
      case 'synced':
        return 'All changes saved to your account';
      case 'error':
        return 'Sync problem — tap Sync now';
      case 'off':
        return 'Cloud sync off (this device only)';
      default:
        return store.cloudEnabled ? 'Signed in' : 'This device only';
    }
  }


  Color _syncColor(BuildContext context, Store store) {
    if (store.syncStatus == 'error') return kRed;
    if (store.syncStatus == 'syncing') return kAmber;
    return mutedColor(context);
  }

  /// One card, one button: the whole cloud story in one place.
  Widget _syncCard(BuildContext context, Store store) {
    final busy = store.syncStatus == 'syncing';
    final err = store.syncError;

    return _card(context, [
      _switchRow(context, Icons.cloud_sync_outlined, 'Sync with my account',
          store.cloudEnabled, (v) {
        store.update(() => store.cloudEnabled = v);
        if (v) unawaited(store.syncNow());
      }),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  err != null
                      ? Icons.error_outline
                      : busy
                          ? Icons.sync
                          : Icons.cloud_done_outlined,
                  size: 18,
                  color: err != null ? kRed : (busy ? kAmber : kTeal),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    store.syncHeadline,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textColor(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              store.syncDetail,
              style: TextStyle(fontSize: 11.5, height: 1.35, color: mutedColor(context)),
            ),
            if (err != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kRed.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(err,
                    style: const TextStyle(fontSize: 11.5, height: 1.35, color: kRed)),
              ),
            ],
            const SizedBox(height: 14),
            PrimaryButton(
              busy ? 'Syncing…' : 'Sync now',
              icon: Icons.sync,
              onPressed: busy
                  ? null
                  : () async {
                      await store.syncNow();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(store.syncHeadline),
                        behavior: SnackBarBehavior.floating,
                      ));
                    },
            ),
            if (!store.cloudEnabled)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Turn sync on to use the same data on your phone and in the browser.',
                  style: TextStyle(fontSize: 11.5, color: mutedColor(context)),
                ),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _section(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
      child: Text(label,
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: mutedColor(context))),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [softShadow(context)],
      ),
      child: Column(children: children),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label,
      {String? trailing, VoidCallback? onTap, bool danger = false}) {
    final color = danger ? kRed : textColor(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 15.5,
                      color: color,
                      fontWeight: danger ? FontWeight.w600 : FontWeight.w400)),
            ),
            if (trailing != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(trailing,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, color: mutedColor(context))),
              ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right,
                size: 18, color: onTap == null ? Colors.transparent : mutedColor(context)),
          ],
        ),
      ),
    );
  }

  Widget _switchRow(BuildContext context, IconData icon, String label, bool value,
      ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 22, color: textColor(context)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(label,
                style: TextStyle(fontSize: 15.5, color: textColor(context))),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: Colors.white,
            activeTrackColor: kTeal,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor:
                isDark(context) ? kDarkLine : const Color(0xFFCBD5D1),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────── actions

  Future<void> _privacy(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Privacy policy'),
        content: const SingleChildScrollView(
          child: Text(
            'MoneyMate keeps your data on your device. When you are signed in it is '
            'also stored in your own Firebase project (Cloud Firestore) so the same '
            'account shows the same data on your phone and in the browser.\n\n'
            '• Collected: your email address, a Firebase user ID, and the '
            'transactions, budget and categories you enter.\n'
            '• Not collected: location, contacts, photos, camera, microphone, '
            'advertising IDs. No analytics or trackers.\n'
            '• Never sold or shared with third parties.\n'
            '• Delete anytime: Settings → Backup file → Delete all my data, or '
            'Delete account (above).\n\n'
            'Full policy: https://moneymate-2ae7a.web.app/privacy.html\n'
            'Contact: w.a.d.shamika@gmail.com',
            style: TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ],
      ),
    );
  }
}
