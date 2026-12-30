import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../sheets/add_sheet.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String filter = 'all';
  String search = '';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  final TextEditingController searchCtrl = TextEditingController();

  List<DateTime> get _months {
    final keys = <String, DateTime>{};
    for (final t in Store.instance.transactions) {
      final m = DateTime(t.date.year, t.date.month);
      keys[monthKey(m)] = m;
    }
    final now = DateTime.now();
    keys[monthKey(DateTime(now.year, now.month))] = DateTime(now.year, now.month);
    final list = keys.values.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final months = _months;
        if (!months.any((m) => monthKey(m) == monthKey(month))) {
          month = months.first;
        }
        final monthTxns = store.txnsOfMonth(month);
        var list = monthTxns.toList();
        if (filter != 'all') list = list.where((t) => t.type == filter).toList();
        if (search.trim().isNotEmpty) {
          final q = search.trim().toLowerCase();
          list = list
              .where((t) =>
                  t.note.toLowerCase().contains(q) ||
                  store.catById(t.categoryId).name.toLowerCase().contains(q))
              .toList();
        }
        list.sort((a, b) => b.date.compareTo(a.date));

        final Map<String, List<Txn>> groups = {};
        for (final t in list) {
          groups.putIfAbsent(dayKey(t.date), () => []).add(t);
        }
        final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 120),
          children: [
            PageTitle('History', trailing: _monthPicker(context, months)),
            const SizedBox(height: 14),
            _searchBox(context),
            const SizedBox(height: 12),
            Row(
              children: [
                _chip(context, 'All', 'all'),
                const SizedBox(width: 8),
                _chip(context, 'Expenses', 'expense'),
                const SizedBox(width: 8),
                _chip(context, 'Income', 'income'),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kTeal, width: 2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Income',
                            style: TextStyle(fontSize: 13, color: mutedColor(context))),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(store.money(store.sumOf(monthTxns, 'income')),
                                style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: kGreen)),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_outward, size: 16, color: kGreen),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 40, color: lineColor(context)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Expenses',
                            style: TextStyle(fontSize: 13, color: mutedColor(context))),
                        const SizedBox(height: 4),
                        Text(store.money(store.sumOf(monthTxns, 'expense')),
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: textColor(context))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (keys.isEmpty)
              SectionCard(child: const EmptyHint('No transactions match your filters'))
            else
              for (final k in keys) _group(context, k, groups[k]!),
          ],
        );
      },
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
          style: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600, color: textColor(context)),
          icon: Icon(Icons.keyboard_arrow_down, size: 18, color: textColor(context)),
          items: months
              .map((m) => DropdownMenuItem(
                    value: monthKey(m),
                    child: Text(monthLabel(m)),
                  ))
              .toList(),
          onChanged: (v) {
            final found = months.firstWhere((m) => monthKey(m) == v);
            setState(() => month = DateTime(found.year, found.month));
          },
        ),
      ),
    );
  }

  Widget _searchBox(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lineColor(context)),
      ),
      child: TextField(
        controller: searchCtrl,
        onChanged: (v) => setState(() => search = v),
        style: TextStyle(fontSize: 15, color: textColor(context)),
        decoration: InputDecoration(
          icon: Icon(Icons.search, size: 20, color: mutedColor(context)),
          hintText: 'Search transactions',
          hintStyle: TextStyle(color: mutedColor(context), fontSize: 15),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, String value) {
    final active = filter == value;
    return GestureDetector(
      onTap: () => setState(() => filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: active ? kTeal : cardColor(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? kTeal : lineColor(context)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : textColor(context))),
      ),
    );
  }

  Widget _group(BuildContext context, String dayKeyValue, List<Txn> txns) {
    final store = Store.instance;
    final total = store.sumOf(txns, 'expense');
    final day = DateTime.parse(dayKeyValue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(dayLabel(day),
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: textColor(context))),
              Text(total > 0 ? store.money(total) : '',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: textColor(context))),
            ],
          ),
        ),
        SectionCard(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < txns.length; i++) ...[
                if (i > 0) const DividerLine(),
                TxnTile(txn: txns[i], onTap: () => showAddSheet(context, txn: txns[i])),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
