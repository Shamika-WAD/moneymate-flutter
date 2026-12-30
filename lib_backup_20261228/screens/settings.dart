import 'package:flutter/material.dart';
import '../data/store.dart';
import '../sheets/widget_sheet.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dialogs.dart';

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
            GestureDetector(
              onTap: () => showProfileDialog(context),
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
                      child: Icon(Icons.person_outline, size: 30, color: mutedColor(context)),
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
                              style: TextStyle(fontSize: 13.5, color: mutedColor(context))),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 20, color: mutedColor(context)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: cardColor(context),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [softShadow(context)],
              ),
              child: Column(
                children: [
                  _row(context, Icons.account_balance_wallet_outlined, 'Monthly Budget',
                      trailing: store.money(store.budget), onTap: () => showBudgetDialog(context)),
                  DividerLine(),
                  _row(context, Icons.layers_outlined, 'Manage Categories',
                      onTap: () => showCategoriesDialog(context)),
                  DividerLine(),
                  _row(context, Icons.widgets_outlined, 'Home Screen Widget',
                      onTap: () => showWidgetSheet(context)),
                  DividerLine(),
                  _row(context, Icons.paid_outlined, 'Currency',
                      trailing: store.currency == 'LKR'
                          ? 'LKR (Sri Lankan Rupee)'
                          : store.currency,
                      onTap: () => showCurrencyDialog(context)),
                  DividerLine(),
                  _switchRow(context, Icons.notifications_none, 'Notifications',
                      store.notifications, (v) => store.update(() => store.notifications = v)),
                  DividerLine(),
                  _switchRow(context, Icons.dark_mode_outlined, 'Dark Mode', store.darkMode,
                      (v) => store.update(() => store.darkMode = v)),
                  DividerLine(),
                  _row(context, Icons.lock_outline, 'App PIN / Security',
                      trailing: store.pin == null ? 'Off' : 'On',
                      onTap: () => showPinDialog(context)),
                  DividerLine(),
                  _row(context, Icons.cloud_upload_outlined, 'Backup & Restore',
                      onTap: () => showBackupDialog(context)),
                  DividerLine(),
                  _row(context, Icons.language, 'Language',
                      trailing: store.language, onTap: () => showLanguageDialog(context)),
                  DividerLine(),
                  _row(context, Icons.help_outline, 'Help & Support',
                      onTap: () => showHelpDialog(context)),
                  DividerLine(),
                  _row(context, Icons.info_outline, 'About',
                      trailing: 'v1.0.0', onTap: () => showAboutAppDialog(context)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => showLogoutDialog(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kTeal, width: 2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                child: const Text('Log Out',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: kTeal)),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text('MoneyMate v1.0.0 · Made in Sri Lanka',
                  style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ),
          ],
        );
      },
    );
  }

  Widget _row(BuildContext context, IconData icon, String label,
      {String? trailing, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 22, color: textColor(context)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 15.5, color: textColor(context))),
            ),
            if (trailing != null)
              Text(trailing, style: TextStyle(fontSize: 14, color: mutedColor(context))),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 18, color: mutedColor(context)),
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
            inactiveTrackColor: isDark(context) ? kDarkLine : const Color(0xFFCBD5D1),
          ),
        ],
      ),
    );
  }
}
