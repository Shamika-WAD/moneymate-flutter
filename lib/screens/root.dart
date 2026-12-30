import 'dart:async';

import 'package:flutter/material.dart';
import '../data/store.dart';
import '../sheets/add_sheet.dart';
import '../theme.dart';
import 'analytics.dart';
import 'dialogs.dart';
import 'history.dart';
import 'home.dart';
import 'settings.dart';

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});
  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> with WidgetsBindingObserver {
  int index = 0;
  bool started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startup());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Pull the newest copy every time the app comes back to the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(Store.instance.autoSync());
    }
  }

  Future<void> _startup() async {
    if (started) return;
    started = true;

    // Deep link used by screenshots / quick access: /?screen=analytics
    final qp = Uri.base.queryParameters['screen'];
    if (qp != null) {
      const map = {'home': 0, 'history': 1, 'analytics': 2, 'settings': 3};
      if (map.containsKey(qp) && mounted) {
        setState(() => index = map[qp] ?? 0);
      }
    }

    final store = Store.instance;
    if (store.pin != null && mounted) {
      await showPinGate(context);
    }
    if (!store.onboarded && mounted) {
      await showWelcomeDialog(context);
    }

    // Sync with the account on every app open (no button needed).
    unawaited(store.autoSync());
  }

  void _goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        return Scaffold(
          extendBody: false,
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: index,
              children: [
                HomeScreen(onGoTo: _goTo),
                const HistoryScreen(),
                const AnalyticsScreen(),
                const SettingsScreen(),
              ],
            ),
          ),
          floatingActionButton: SizedBox(
            width: 62,
            height: 62,
            child: FloatingActionButton(
              onPressed: () => showAddSheet(context),
              backgroundColor: kTeal,
              elevation: 6,
              shape: const CircleBorder(),
              child: const Icon(Icons.add, size: 32, color: Colors.white),
            ),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: _bottomNav(context),
        );
      },
    );
  }

  Widget _bottomNav(BuildContext context) {
    Widget item(int i, IconData icon, String label) {
      final active = index == i;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _goTo(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 23, color: active ? kTeal : mutedColor(context)),
                const SizedBox(height: 3),
                Text(label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: active ? kTeal : mutedColor(context),
                    )),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: cardColor(context),
        border: Border(top: BorderSide(color: lineColor(context))),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(isDark(context) ? 0.4 : 0.05),
              blurRadius: 12,
              offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              item(0, Icons.home_outlined, 'Home'),
              item(1, Icons.access_time, 'History'),
              const SizedBox(width: 70), // hole for the FAB
              item(2, Icons.bar_chart, 'Analytics'),
              item(3, Icons.settings_outlined, 'Settings'),
            ],
          ),
        ),
      ),
    );
  }
}
