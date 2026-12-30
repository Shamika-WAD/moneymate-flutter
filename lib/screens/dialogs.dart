import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../auth/auth_service.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/common.dart';

Widget _card(BuildContext context,
    {required String title, String? subtitle, required List<Widget> children}) {
  return Dialog(
    backgroundColor: cardColor(context),
    insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400, maxHeight: 620),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: textColor(context))),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle,
                  style: TextStyle(fontSize: 13.5, color: mutedColor(context))),
            ],
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
  );
}

Widget _actions(BuildContext context,
    {required VoidCallback onCancel,
    required String confirmLabel,
    required VoidCallback onConfirm,
    bool danger = false}) {
  return Row(
    children: [
      Expanded(
        child: SizedBox(
          height: 46,
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: lineColor(context)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            child: Text('Cancel',
                style: TextStyle(color: textColor(context), fontWeight: FontWeight.w600)),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: SizedBox(
          height: 46,
          child: ElevatedButton(
            onPressed: onConfirm,
            style: ElevatedButton.styleFrom(
              backgroundColor: danger ? kRed : kTeal,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    ],
  );
}

Widget _optionRow(BuildContext context, String label,
    {bool selected = false, String? trailing, VoidCallback? onTap, IconData? icon}) {
  return InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: lineColor(context)))),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: textColor(context)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(label,
                style: TextStyle(fontSize: 15, color: textColor(context))),
          ),
          if (selected) const Icon(Icons.check, size: 18, color: kTeal),
          if (trailing != null)
            Text(trailing, style: TextStyle(fontSize: 13, color: mutedColor(context))),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------------ profile
Future<void> showProfileDialog(BuildContext context) async {
  final store = Store.instance;
  final nameCtrl = TextEditingController(text: store.name);
  final emailCtrl = TextEditingController(text: store.email);
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx, title: 'Your Profile', subtitle: 'Shown across the app.', children: [
      TextField(
        controller: nameCtrl,
        decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: emailCtrl,
        decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 18),
      _actions(
        ctx,
        onCancel: () => Navigator.pop(ctx),
        confirmLabel: 'Save',
        onConfirm: () {
          store.update(() {
            store.name = nameCtrl.text.trim().isEmpty ? 'Friend' : nameCtrl.text.trim();
            store.email = emailCtrl.text.trim();
          });
          Navigator.pop(ctx);
        },
      ),
    ]),
  );
  nameCtrl.dispose();
  emailCtrl.dispose();
}

// ------------------------------------------------------------------- budget
Future<void> showBudgetDialog(BuildContext context) async {
  final store = Store.instance;
  final ctrl = TextEditingController(text: store.budget.toStringAsFixed(0));
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx,
        title: 'Monthly Budget',
        subtitle: 'Set the amount you want to spend each month.',
        children: [
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: 'Budget (${store.currency})',
                border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 18),
          _actions(
            ctx,
            onCancel: () => Navigator.pop(ctx),
            confirmLabel: 'Save',
            onConfirm: () {
              final v = double.tryParse(ctrl.text.trim());
              if (v == null || v <= 0) {
                ScaffoldMessenger.of(ctx)
                    .showSnackBar(const SnackBar(content: Text('Enter a valid budget')));
                return;
              }
              store.update(() => store.budget = v);
              Navigator.pop(ctx);
            },
          ),
        ]),
  );
  ctrl.dispose();
}

// --------------------------------------------------------------- categories
Future<void> showCategoriesDialog(BuildContext context) async {
  final store = Store.instance;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final nameCtrl = TextEditingController();
        var newType = 'expense';
        return _card(ctx,
            title: 'Manage Categories',
            subtitle: "Built-in categories can't be removed.", children: [
          ...store.categories.map((c) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    CategoryAvatar(cat: c, size: 30, iconSize: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('${c.name} · ${c.isIncome ? 'income' : 'expense'}',
                          style: TextStyle(fontSize: 14, color: textColor(ctx))),
                    ),
                    if (c.builtin)
                      Text('built-in', style: TextStyle(fontSize: 12, color: mutedColor(ctx)))
                    else
                      GestureDetector(
                        onTap: () {
                          store.deleteCategory(c.id);
                          setState(() {});
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.close, size: 16, color: kRed),
                        ),
                      ),
                  ],
                ),
              )),
          const SizedBox(height: 14),
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
                labelText: 'New category name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: newType,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'expense', child: Text('Expense')),
                    DropdownMenuItem(value: 'income', child: Text('Income')),
                  ],
                  onChanged: (v) => newType = v ?? 'expense',
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kTeal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    store.addCategory(ExpenseCategory(
                      id: 'c${DateTime.now().microsecondsSinceEpoch}',
                      name: name,
                      iconKey: 'dots',
                      colorValue: 0xFF0EA5E9,
                      isIncome: newType == 'income',
                      builtin: false,
                    ));
                    nameCtrl.clear();
                    setState(() {});
                  },
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _actions(ctx,
              onCancel: () => Navigator.pop(ctx),
              confirmLabel: 'Done',
              onConfirm: () => Navigator.pop(ctx)),
        ]);
      },
    ),
  );
}

// ----------------------------------------------------------------- currency
Future<void> showCurrencyDialog(BuildContext context) async {
  final store = Store.instance;
  const options = {
    'LKR': 'LKR — Sri Lankan Rupee',
    'USD': 'USD — US Dollar',
    'EUR': 'EUR — Euro',
    'INR': 'INR — Indian Rupee',
    'GBP': 'GBP — Pound Sterling',
  };
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx, title: 'Currency', subtitle: 'Applies to all amounts.', children: [
      ...options.entries.map((e) => _optionRow(ctx, e.value,
          selected: store.currency == e.key,
          onTap: () {
            store.update(() => store.currency = e.key);
            Navigator.pop(ctx);
          })),
    ]),
  );
}

// ----------------------------------------------------------------- language
Future<void> showLanguageDialog(BuildContext context) async {
  final store = Store.instance;
  const options = ['English', 'සිංහල (Sinhala)', 'தமிழ் (Tamil)'];
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx, title: 'Language', subtitle: 'More languages are on the roadmap.', children: [
      ...options.map((o) => _optionRow(ctx, o, selected: store.language == o, onTap: () {
        if (o != 'English') {
          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
              content: Text('Translation coming soon — staying in English')));
          Navigator.pop(ctx);
          return;
        }
        store.update(() => store.language = o);
        Navigator.pop(ctx);
      })),
    ]),
  );
}

// ---------------------------------------------------------------------- PIN
Future<void> showPinDialog(BuildContext context) async {
  final store = Store.instance;
  if (store.pin != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _card(ctx, title: 'App PIN / Security', subtitle: 'PIN is currently ON.', children: [
        _actions(ctx,
            onCancel: () => Navigator.pop(ctx),
            confirmLabel: 'Remove PIN',
            danger: true,
            onConfirm: () {
              store.update(() => store.pin = null);
              Navigator.pop(ctx);
            }),
      ]),
    );
    return;
  }
  final pinCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx,
        title: 'App PIN / Security',
        subtitle: 'A 4-digit PIN is asked each time the app opens. Stored on this device only.',
        children: [
          TextField(
            controller: pinCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New 4-digit PIN', border: OutlineInputBorder()),
          ),
          TextField(
            controller: confirmCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Confirm PIN', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          _actions(ctx,
              onCancel: () => Navigator.pop(ctx),
              confirmLabel: 'Save PIN',
              onConfirm: () {
                final a = pinCtrl.text.trim();
                final b = confirmCtrl.text.trim();
                if (a.length != 4 || int.tryParse(a) == null) {
                  ScaffoldMessenger.of(ctx)
                      .showSnackBar(const SnackBar(content: Text('PIN must be 4 digits')));
                  return;
                }
                if (a != b) {
                  ScaffoldMessenger.of(ctx)
                      .showSnackBar(const SnackBar(content: Text('PINs do not match')));
                  return;
                }
                store.update(() => store.pin = a);
                Navigator.pop(ctx);
              }),
        ]),
  );
  pinCtrl.dispose();
  confirmCtrl.dispose();
}

// ------------------------------------------------------------------- backup
Future<void> showBackupDialog(BuildContext context) async {
  final store = Store.instance;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx,
        title: 'Backup & Restore',
        subtitle: 'Copy a JSON backup to the clipboard, or restore one from it.', children: [
      _optionRow(ctx, 'Export backup to clipboard', icon: Icons.download_outlined, onTap: () async {
        final json = const JsonEncoder.withIndent('  ').convert(store.toJson());
        await Clipboard.setData(ClipboardData(text: json));
        if (ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(content: Text('Backup copied — paste it somewhere safe')));
          Navigator.pop(ctx);
        }
      }),
      _optionRow(ctx, 'Import backup from clipboard', icon: Icons.upload_outlined, onTap: () async {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        try {
          final decoded = jsonDecode(data?.text ?? '') as Map<String, dynamic>;
          if (!decoded.containsKey('transactions')) throw const FormatException('bad file');
          store.restoreJson(decoded);
          if (ctx.mounted) {
            ScaffoldMessenger.of(ctx)
                .showSnackBar(const SnackBar(content: Text('Backup restored ✓')));
            Navigator.pop(ctx);
          }
        } catch (_) {
          if (ctx.mounted) {
            ScaffoldMessenger.of(ctx)
                .showSnackBar(const SnackBar(content: Text('That clipboard text is not a backup')));
          }
        }
      }),
      _optionRow(ctx, 'Delete all my data', icon: Icons.delete_forever, onTap: () async {
        final ok = await showDialog<bool>(
          context: ctx,
          builder: (c) => AlertDialog(
            title: const Text('Delete everything?'),
            content: const Text('All transactions and custom categories will be removed '
                'from this device and from your account. This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Delete', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
        if (ok == true) {
          store.deleteAllData();
          if (ctx.mounted) {
            Navigator.pop(ctx);
          }
        }
      }),
      const SizedBox(height: 16),
      _actions(ctx,
          onCancel: () => Navigator.pop(ctx),
          confirmLabel: 'Done',
          onConfirm: () => Navigator.pop(ctx)),
    ]),
  );
}

// --------------------------------------------------------------- help/about
Future<void> showHelpDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx, title: 'Help & Support', subtitle: 'Quick answers.', children: [
      _qa(ctx, 'How do I add an expense?',
          'Tap the big + button, key in the amount, pick a category, then Save.'),
      _qa(ctx, 'Where is my data stored?',
          'On this device, and - when sync is on - in your own Firebase project (Cloud Firestore). The same account shows the same data on every device.'),
      _qa(ctx, 'How do I deploy this?',
          'flutter build web, then firebase deploy — see SETUP.md in the project root.'),
      _qa(ctx, 'How do I add the home-screen widget?',
          'Android: Settings -> Home screen widget -> Add to home screen. If the launcher cannot pin it, long-press the home screen -> Widgets -> MoneyMate. On the web use the browser menu -> Add to Home screen.'),
      _qa(ctx, 'Contact', 'w.a.d.shamika@gmail.com'),
      const SizedBox(height: 10),
      _actions(ctx,
          onCancel: () => Navigator.pop(ctx),
          confirmLabel: 'Got it',
          onConfirm: () => Navigator.pop(ctx)),
    ]),
  );
}

Widget _qa(BuildContext context, String q, String a) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(q,
              style: TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.w700, color: textColor(context))),
          const SizedBox(height: 2),
          Text(a, style: TextStyle(fontSize: 13.5, height: 1.45, color: mutedColor(context))),
        ],
      ),
    );

Future<void> showAboutAppDialog(BuildContext context) async {
  final store = Store.instance;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _card(ctx, title: 'MoneyMate', subtitle: 'Version 1.0.0 · Build 2026.12', children: [
      Text(
        'A clean, offline-first expense tracker for Sri Lanka, built with Flutter. '
        'Budgets, categories, analytics and a widget designer — all in LKR by default.\n\n'
        'Storage: ${store.transactions.length} transactions · ${store.categories.length} categories',
        style: TextStyle(fontSize: 13.5, height: 1.5, color: mutedColor(ctx)),
      ),
      const SizedBox(height: 16),
      _actions(ctx,
          onCancel: () => Navigator.pop(ctx),
          confirmLabel: 'Close',
          onConfirm: () => Navigator.pop(ctx)),
    ]),
  );
}

Future<void> showSignOutDialog(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _card(
      ctx,
      title: 'Sign out?',
      subtitle: 'Your data stays safe in your account — sign back in to see it again.',
      children: [
        _actions(ctx,
            onCancel: () => Navigator.pop(ctx, false),
            confirmLabel: 'Sign out',
            danger: true,
            onConfirm: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  if (ok == true) {
    // push anything still queued, then clear the in-memory session
    await Store.instance.pushToCloud();
    await AuthService.instance.signOut();
    Store.instance.clearSession();
  }
}

/// Kept so older call sites (and the old guide) keep compiling.
Future<void> showLogoutDialog(BuildContext context) => showSignOutDialog(context);

// ------------------------------------------------------------------ welcome
Future<void> showWelcomeDialog(BuildContext context) async {
  final store = Store.instance;
  final nameCtrl = TextEditingController(text: store.name);
  final emailCtrl = TextEditingController(text: store.email);
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      backgroundColor: cardColor(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('💰', style: TextStyle(fontSize: 46)),
            const SizedBox(height: 8),
            Text('MoneyMate',
                style: TextStyle(
                    fontSize: 27, fontWeight: FontWeight.w800, color: textColor(ctx))),
            const SizedBox(height: 8),
            Text('Track your expenses, stay on budget, and manage your money — beautifully.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: mutedColor(ctx))),
            const SizedBox(height: 18),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 18),
            PrimaryButton('Get Started', onPressed: () {
              store.update(() {
                store.name = nameCtrl.text.trim().isEmpty ? 'Friend' : nameCtrl.text.trim();
                store.email = emailCtrl.text.trim();
                store.onboarded = true;
              });
              Navigator.pop(ctx);
            }),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------------ PIN gate
Future<void> showPinGate(BuildContext context) async {
  final store = Store.instance;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _PinGate(expected: store.pin ?? '', onUnlocked: () => Navigator.pop(ctx)),
  );
}

class _PinGate extends StatefulWidget {
  const _PinGate({required this.expected, required this.onUnlocked});
  final String expected;
  final VoidCallback onUnlocked;
  @override
  State<_PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<_PinGate> {
  String buffer = '';

  void _tap(String k) {
    setState(() {
      if (k == '<') {
        buffer = buffer.isEmpty ? '' : buffer.substring(0, buffer.length - 1);
      } else if (buffer.length < 4) {
        buffer += k;
      }
    });
    if (buffer.length == 4) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        if (buffer == widget.expected) {
          widget.onUnlocked();
        } else {
          setState(() => buffer = '');
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Wrong PIN')));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<'];
    return Dialog(
      backgroundColor: cardColor(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 40, color: kTeal),
            const SizedBox(height: 10),
            Text('Enter PIN',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: textColor(context))),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < buffer.length;
                return Container(
                  width: 15,
                  height: 15,
                  margin: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? kTeal : Colors.transparent,
                    border: Border.all(color: kTeal, width: 2),
                  ),
                );
              }),
            ),
            const SizedBox(height: 18),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.1,
              children: keys.map((k) {
                if (k.isEmpty) return const SizedBox.shrink();
                return InkWell(
                  onTap: () => _tap(k),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark(context) ? kDarkLine : kAppBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: k == '<'
                          ? Icon(Icons.backspace_outlined, size: 18, color: textColor(context))
                          : Text(k,
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: textColor(context))),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
