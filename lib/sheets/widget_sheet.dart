import 'package:flutter/material.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'add_sheet.dart';

const List<List<String>> _widgetItems = [
  ['spent', "This Month's Spent"],
  ['remaining', 'Remaining Budget'],
  ['progress', 'Progress Bar'],
  ['daysLeft', 'Days Left This Month'],
  ['today', "Today's Spending"],
  ['topCat', 'Top Category'],
  ['lastTxn', 'Last Transaction'],
  ['balance', 'Account Balance'],
];

Future<void> showWidgetSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withOpacity(0.55),
    builder: (_) => const WidgetSheet(),
  );
}

class WidgetSheet extends StatefulWidget {
  const WidgetSheet({super.key});
  @override
  State<WidgetSheet> createState() => _WidgetSheetState();
}

class _WidgetSheetState extends State<WidgetSheet> {
  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final media = MediaQuery.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.94),
      decoration: BoxDecoration(
        color: isDark(context) ? kDarkBg : kAppBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: () => Navigator.pop(context),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: cardColor(context), shape: BoxShape.circle),
                    child: Icon(Icons.arrow_back, size: 20, color: textColor(context)),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text('Widget',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: textColor(context))),
                      Text('Choose what to show',
                          style: TextStyle(fontSize: 13, color: mutedColor(context))),
                    ],
                  ),
                ),
                const SizedBox(width: 38),
              ],
            ),
            const SizedBox(height: 16),
            _preview(context, store),
            _sizePicker(context, store),
            const SizedBox(height: 18),
            Text('SHOW ON WIDGET',
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: mutedColor(context))),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cardColor(context),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [softShadow(context)],
              ),
              child: Column(
                children: [
                  for (var i = 0; i < _widgetItems.length; i++) ...[
                    if (i > 0) DividerLine(),
                    _toggleRow(context, store, _widgetItems[i][0], _widgetItems[i][1]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('QUICK ACTION',
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: mutedColor(context))),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: cardColor(context),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [softShadow(context)],
              ),
              child: Row(
                children: [
                  Icon(Icons.add, size: 18, color: textColor(context)),
                  const SizedBox(width: 8),
                  Text('Add Expense button - Always ON',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: textColor(context))),
                  const Spacer(),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(color: kTeal, shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 14, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            PrimaryButton('Add to home screen', onPressed: () => _addToHome(context)),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                showAddSheet(context);
              },
              child: const Center(
                child: Text('Add an expense now',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: kTeal)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToHome(BuildContext context) async {
    final store = Store.instance;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await store.pushHomeWidget();
    final pinned = await store.pinHomeWidget();

    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(pinned
          ? 'Widget added to your home screen.'
          : 'On the phone: long-press the home screen -> Widgets -> MoneyMate. '
              'In a browser: menu -> "Add to Home screen".'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
    ));
  }

  Widget _sizePicker(BuildContext context, Store store) {
    const options = <List<Object>>[
      [2, 'Small'],
      [4, 'Medium'],
      [6, 'Large'],
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('WIDGET SIZE',
              style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w800,
                  color: mutedColor(context))),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final o in options)
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final lines = o[0] as int;
                      setState(() => store.widgetRows = lines);
                      store.save();
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: store.widgetRows == o[0]
                            ? kTeal
                            : cardColor(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: store.widgetRows == o[0]
                                ? kTeal
                                : (isDark(context) ? kDarkLine : kLightLine)),
                      ),
                      child: Column(
                        children: [
                          Text(o[1] as String,
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: store.widgetRows == o[0]
                                      ? Colors.white
                                      : textColor(context))),
                          Text('${o[0]} lines',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: store.widgetRows == o[0]
                                      ? Colors.white70
                                      : mutedColor(context))),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
              'You can also drag the widget bigger or smaller on the home screen - it adds or drops lines to fit.',
              style: TextStyle(
                  fontSize: 11, height: 1.3, color: mutedColor(context))),
        ],
      ),
    );
  }  Widget _preview(BuildContext context, Store store) {
    final now = DateTime.now();
    final month = store.txnsOfMonth(now);
    final spent = store.sumOf(month, 'expense');
    final income = store.sumOf(month, 'income');
    final budget = store.budget;
    final pct = percentOf(spent, budget);
    final rows = <List<String>>[];

    if (store.widget['remaining'] == true) {
      rows.add(['Remaining Budget', store.money((budget - spent).clamp(0, double.infinity))]);
    }
    if (store.widget['daysLeft'] == true) {
      rows.add(['Days Left', '${store.daysLeftInMonth}']);
    }
    if (store.widget['today'] == true) {
      rows.add(["Today's Spending", store.money(store.sumOf(store.txnsOfDay(now), 'expense'))]);
    }
    if (store.widget['topCat'] == true) {
      final top = store.byCategory(month);
      rows.add(['Top Category', top.isEmpty ? '—' : top.first.cat.name]);
    }
    if (store.widget['lastTxn'] == true) {
      final last = store.lastTxn;
      rows.add([
        'Last Transaction',
        last == null ? '—' : '${last.note.isEmpty ? store.catById(last.categoryId).name : last.note} · ${store.money(last.amount)}'
      ]);
    }
    if (store.widget['balance'] == true) {
      rows.add(['Account Balance', store.money(income - spent)]);
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [softShadow(context)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("This Month's Spent",
              style: TextStyle(fontSize: 14, color: mutedColor(context))),
          const SizedBox(height: 2),
          Text(store.money(spent),
              style: TextStyle(
                  fontSize: 29, fontWeight: FontWeight.w800, color: textColor(context))),
          const SizedBox(height: 8),
          if (store.widget['progress'] != false) BudgetProgressBar(value: pct / 100),
          for (final r in rows.take(store.widgetRows))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(r[0], style: TextStyle(fontSize: 14, color: mutedColor(context))),
                  Text(r[1],
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor(context))),
                ],
              ),
            ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                showAddSheet(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: kTeal,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Expense',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleRow(BuildContext context, Store store, String key, String label) {
    final locked = key == 'spent';
    final on = locked ? true : (store.widget[key] == true);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(fontSize: 15, color: textColor(context))),
          ),
          Switch(
            value: on,
            onChanged: locked
                ? null
                : (v) {
                    store.update(() => store.widget[key] = v);
                    setState(() {});
                  },
            activeColor: Colors.white,
            activeTrackColor: kTeal,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: isDark(context) ? kDarkLine : const Color(0xFFCBD5D1),
          ),
          if (locked)
            Icon(Icons.lock_outline, size: 16, color: mutedColor(context)),
        ],
      ),
    );
  }
}
