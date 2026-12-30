import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../sheets/add_sheet.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onGoTo});
  final ValueChanged<int> onGoTo;

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final month = store.txnsOfMonth(now);
        final spent = store.sumOf(month, 'expense');
        final budget = store.budget;
        final remaining = budget - spent;
        final pct = percentFloor(spent, budget);
        final today = store.txnsOfDay(now);
        final yestDay = now.subtract(const Duration(days: 1));
        final yest = store.txnsOfDay(yestDay);
        final top = store.byCategory(month).take(4).toList();
        final hour = now.hour;
        final greeting = hour < 12
            ? 'Good morning,'
            : hour < 17
                ? 'Good afternoon,'
                : 'Good evening,';

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
          children: [
            Text(greeting,
                style: TextStyle(fontSize: 15, color: mutedColor(context))),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text("Let's manage your money",
                      style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: textColor(context))),
                ),
                const Text('🌱', style: TextStyle(fontSize: 22)),
              ],
            ),
            const SizedBox(height: 16),
            GradientCard(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Monthly Spent',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                          const SizedBox(height: 2),
                          Text(store.money(spent),
                              style: const TextStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Remaining Budget',
                            style: TextStyle(
                                fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                        const SizedBox(height: 2),
                        Text(store.money(remaining < 0 ? 0 : remaining),
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        Text('of ${store.money(budget)}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                BudgetProgressBar(value: pct / 100, onTeal: true),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      pct > 100
                          ? 'Over budget'
                          : pct >= 85
                              ? 'Almost at your limit'
                              : "You're on track!",
                      style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.95)),
                    ),
                    Text('$pct%',
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.95))),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${store.daysLeftInMonth} days left this month',
                    style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.9))),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: QuickAction(
                    label: 'Add Expense',
                    icon: Icons.add,
                    background: isDark(context) ? const Color(0xFF14332B) : const Color(0xFFE3F4EE),
                    foreground: kTeal,
                    onTap: () => showAddSheet(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickAction(
                    label: 'Add Income',
                    icon: Icons.arrow_upward,
                    background: isDark(context) ? const Color(0xFF16283C) : const Color(0xFFE3EEFB),
                    foreground: const Color(0xFF2563EB),
                    onTap: () => showAddSheet(context, initialType: 'income'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickAction(
                    label: 'Scan / Note',
                    icon: Icons.document_scanner_outlined,
                    background: isDark(context) ? const Color(0xFF332D14) : const Color(0xFFFBF3DC),
                    foreground: kAmber,
                    onTap: () => showAddSheet(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickAction(
                    label: 'Reports',
                    icon: Icons.bar_chart,
                    background: isDark(context) ? const Color(0xFF241A3D) : const Color(0xFFEFE9FB),
                    foreground: const Color(0xFF7C3AED),
                    onTap: () => onGoTo(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader('Top Categories This Month',
                      actionLabel: 'See All ›', onAction: () => onGoTo(2)),
                  const SizedBox(height: 12),
                  if (top.isEmpty)
                    const EmptyHint('No expenses yet')
                  else
                    Row(
                      children: top.map((ct) {
                        final share = percentOf(ct.total, spent);
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                            decoration: BoxDecoration(
                              color: isDark(context) ? const Color(0xFF1C2925) : kAppBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                      color: ct.cat.color, shape: BoxShape.circle),
                                ),
                                const SizedBox(height: 6),
                                Text(ct.cat.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: textColor(context))),
                                const SizedBox(height: 2),
                                Text(fmtAmount(ct.total),
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: textColor(context))),
                                Text('$share%',
                                    style: TextStyle(
                                        fontSize: 11, color: mutedColor(context))),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
            _daySection(context, 'Today', store.sumOf(today, 'expense'), today,
                'Nothing recorded today'),
            if (yest.isNotEmpty)
              _daySection(context, 'Yesterday', store.sumOf(yest, 'expense'), yest,
                  'Nothing recorded yesterday'),
          ],
        );
      },
    );
  }

  Widget _daySection(
      BuildContext context, String title, double total, List<Txn> txns, String emptyText) {
    final store = Store.instance;
    final sorted = txns.toList()..sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: textColor(context))),
              Text(store.money(total),
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: textColor(context))),
            ],
          ),
        ),
        SectionCard(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: sorted.isEmpty
              ? const EmptyHint('Nothing recorded today')
              : Column(
                  children: [
                    for (var i = 0; i < sorted.length; i++) ...[
                      if (i > 0) const DividerLine(),
                      TxnTile(
                        txn: sorted[i],
                        onTap: () => showAddSheet(context, txn: sorted[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
