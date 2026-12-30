import 'package:flutter/material.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool weekMode = false;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  List<DateTime> get _months {
    final keys = <String, DateTime>{};
    for (final t in Store.instance.transactions) {
      keys[monthKey(DateTime(t.date.year, t.date.month))] = DateTime(t.date.year, t.date.month);
    }
    final now = DateTime.now();
    keys[monthKey(DateTime(now.year, now.month))] = DateTime(now.year, now.month);
    return keys.values.toList()..sort((a, b) => b.compareTo(a));
  }

  List<ChartBar> _bars() {
    final store = Store.instance;
    final now = DateTime.now();
    if (weekMode) {
      final bars = <ChartBar>[];
      for (var i = 6; i >= 0; i--) {
        final d = now.subtract(Duration(days: i));
        bars.add(ChartBar(weekdayShort(d.weekday), store.sumOf(store.txnsOfDay(d), 'expense')));
      }
      return bars;
    }
    final isCurrent = monthKey(month) == monthKey(now);
    final lastDay = isCurrent
        ? now.day
        : DateTime(month.year, month.month + 1, 0).day;
    final bars = <ChartBar>[];
    for (var d = 1; d <= lastDay; d++) {
      final day = DateTime(month.year, month.month, d);
      bars.add(ChartBar('$d', store.sumOf(store.txnsOfDay(day), 'expense')));
    }
    return bars;
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final months = _months;
        if (!months.any((m) => monthKey(m) == monthKey(month))) month = months.first;

        final now = DateTime.now();
        final periodTxns = weekMode
            ? List.generate(7, (i) => now.subtract(Duration(days: 6 - i)))
                .expand((d) => store.txnsOfDay(d))
                .toList()
            : store.txnsOfMonth(month);
        final spent = store.sumOf(periodTxns, 'expense');
        final budget = store.budget;
        final pct = percentFloor(spent, budget);
        final byCat = store.byCategory(periodTxns);

        final prev = DateTime(now.year, now.month - 1);
        final prevSpent = store.sumOf(store.txnsOfMonth(prev), 'expense');

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
          children: [
            PageTitle('Analytics', trailing: _monthPicker(context, months)),
            const SizedBox(height: 14),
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
                    _segmented(context),
                  ],
                ),
                const SizedBox(height: 16),
                BudgetProgressBar(value: pct / 100, onTeal: true),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$pct% of ${store.money(budget)} budget.',
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.95))),
                    Row(
                      children: [
                        Icon(
                          pct >= 85 ? Icons.warning_amber_rounded : Icons.trending_up,
                          size: 15,
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          pct > 100
                              ? 'Over budget'
                              : pct >= 85
                                  ? 'Near your limit'
                                  : "You're on track!",
                          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.95)),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(weekMode ? 'Last 7 Days Spending' : 'Monthly Spending Trend'),
                  const SizedBox(height: 12),
                  BarChart(bars: _bars(), unit: store.currencySymbol.trim()),
                ],
              ),
            ),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('Spending by Category'),
                  const SizedBox(height: 14),
                  if (byCat.isEmpty)
                    const EmptyHint('No expenses in this period')
                  else
                    Row(
                      children: [
                        DonutChart(
                          segments: byCat
                              .map((c) => DonutSegment(c.cat.color, c.total))
                              .toList(),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            children: byCat.take(6).map((c) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 11,
                                      height: 11,
                                      decoration: BoxDecoration(
                                          color: c.cat.color, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(c.cat.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 13.5, color: textColor(context))),
                                    ),
                                    Text('${percentOf(c.total, spent)}%',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: mutedColor(context))),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('Top Categories'),
                  const SizedBox(height: 12),
                  if (byCat.isEmpty)
                    const EmptyHint('No expenses in this period')
                  else
                    for (final c in byCat.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CategoryAvatar(cat: c.cat, size: 34, iconSize: 17),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(c.cat.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: textColor(context))),
                                ),
                                Text(store.money(c.total),
                                    style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: textColor(context))),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: Stack(
                                children: [
                                  Container(height: 7, color: lineColor(context)),
                                  FractionallySizedBox(
                                    widthFactor: (c.total / byCat.first.total).clamp(0.04, 1.0),
                                    child: Container(height: 7, color: c.cat.color),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                prevSpent <= 0
                    ? "You're on track! Keep logging to see month-on-month insights."
                    : spent <= prevSpent
                        ? "You're on track! Spending is ${percentOf(prevSpent - spent, prevSpent)}% lower than last month."
                        : 'Spending is ${percentOf(spent - prevSpent, prevSpent)}% higher than last month.',
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textColor(context)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _segmented(BuildContext context) {
    Widget btn(String label, bool active, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? kTealDeep : Colors.white.withValues(alpha: 0.9),
                )),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          btn('Week', weekMode, () => setState(() => weekMode = true)),
          btn('Month', !weekMode, () => setState(() => weekMode = false)),
        ],
      ),
    );
  }

  Widget _monthPicker(BuildContext context, List<DateTime> months) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: lineColor(context)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: monthKey(month),
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor(context)),
          icon: Icon(Icons.keyboard_arrow_down, size: 18, color: textColor(context)),
          items: months
              .map((m) => DropdownMenuItem(value: monthKey(m), child: Text(monthLabel(m))))
              .toList(),
          onChanged: (v) {
            final found = months.firstWhere((m) => monthKey(m) == v);
            setState(() => month = DateTime(found.year, found.month));
          },
        ),
      ),
    );
  }
}
