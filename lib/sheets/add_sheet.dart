import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';

/// Modal bottom sheet used to add or edit a transaction.
Future<void> showAddSheet(
  BuildContext context, {
  Txn? txn,
  String initialType = 'expense',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => AddSheet(txn: txn, initialType: initialType),
  );
}

class AddSheet extends StatefulWidget {
  const AddSheet({super.key, this.txn, this.initialType = 'expense'});
  final Txn? txn;
  final String initialType;

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  late String type;
  late String amountStr;
  late String categoryId;
  late String method;
  late DateTime date;
  late TextEditingController noteCtrl;

  bool get isEditing => widget.txn != null;

  @override
  void initState() {
    super.initState();
    final t = widget.txn;
    type = t?.type ?? widget.initialType;
    amountStr = t == null ? '0' : _plain(t.amount);
    date = t?.date ?? DateTime.now();
    method = t?.method ?? 'cash';
    noteCtrl = TextEditingController(text: t?.note ?? '');
    final cats = _categoriesForType();
    categoryId = t?.categoryId ?? (cats.isEmpty ? 'other' : cats.first.id);
    if (!cats.any((c) => c.id == categoryId) && cats.isNotEmpty) {
      categoryId = cats.first.id;
    }
  }

  String _plain(double v) =>
      (v - v.roundToDouble()).abs() < 0.005 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  List<ExpenseCategory> _categoriesForType() => Store.instance.categories
      .where((c) => c.isIncome == (type == 'income'))
      .toList();

  @override
  void dispose() {
    noteCtrl.dispose();
    super.dispose();
  }

  void _pressKey(String k) {
    setState(() {
      if (k == '<') {
        amountStr = amountStr.length > 1 ? amountStr.substring(0, amountStr.length - 1) : '0';
      } else if (k == '.') {
        if (!amountStr.contains('.')) amountStr = '$amountStr.';
      } else {
        if (amountStr.contains('.') && amountStr.split('.')[1].length >= 2) return;
        if (amountStr.replaceAll('.', '').length >= 10) return;
        amountStr = amountStr == '0' ? k : amountStr + k;
      }
    });
  }

  double get _amount {
    final v = double.tryParse(amountStr);
    return v ?? 0;
  }

  String get _display {
    final parts = amountStr.split('.');
    final intPart = parts[0].isEmpty
        ? '0'
        : fmtAmount(double.tryParse(parts[0]) ?? 0);
    return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date),
    );
    setState(() {
      date = DateTime(picked.year, picked.month, picked.day, time?.hour ?? date.hour,
          time?.minute ?? date.minute);
    });
  }

  void _save() {
    if (_amount <= 0) {
      _toast('Enter an amount greater than zero');
      return;
    }
    final store = Store.instance;
    final note = noteCtrl.text.trim();
    if (isEditing) {
      store.replaceTxn(widget.txn!.copyWith(
        type: type,
        amount: _amount,
        categoryId: categoryId,
        note: note,
        date: date,
        method: method,
      ));
    } else {
      store.addTxn(Txn(
        id: 'txn-${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        amount: _amount,
        categoryId: categoryId,
        note: note,
        date: date,
        method: method,
      ));
    }
    Navigator.of(context).pop();
    _toast(isEditing ? 'Transaction updated' : (type == 'expense' ? 'Expense saved' : 'Income saved'));
  }

  void _toast(String msg) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF132420),
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      duration: const Duration(milliseconds: 1800),
    ));
  }

  Future<void> _delete() async {
    final store = Store.instance;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    store.deleteTxn(widget.txn!.id);
    Navigator.of(context).pop();
    _toast('Transaction deleted');
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final media = MediaQuery.of(context);
    final cats = _categoriesForType();
    final isDarkMode = isDark(context);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.94),
        child: Container(
          decoration: BoxDecoration(
            color: isDarkMode ? kDarkBg : kAppBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Transaction' : (type == 'expense' ? 'Add Expense' : 'Add Income'),
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800, color: textColor(context)),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            color: cardColor(context), shape: BoxShape.circle),
                        child: Icon(Icons.close, size: 20, color: textColor(context)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _segmented(context),
                const SizedBox(height: 16),
                _amountBox(context),
                const SizedBox(height: 12),
                _keypad(context),
                const SizedBox(height: 16),
                _categoryGrid(context, cats),
                const SizedBox(height: 12),
                _dateRow(context),
                const SizedBox(height: 12),
                _noteField(context),
                const SizedBox(height: 16),
                Text('Payment Method',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: textColor(context))),
                const SizedBox(height: 8),
                _paymentChips(context),
                const SizedBox(height: 18),
                PrimaryButton(
                  isEditing ? 'Save Changes' : (type == 'expense' ? 'Save Expense' : 'Save Income'),
                  onPressed: _save,
                ),
                if (isEditing) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _delete,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: kRed),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      child: const Text('Delete Transaction',
                          style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text('Stored on this device · ${store.currency}',
                    style: TextStyle(fontSize: 11.5, color: mutedColor(context))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segmented(BuildContext context) {
    Widget seg(String label, String value) {
      final active = type == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() {
            type = value;
            final cats = _categoriesForType();
            if (!cats.any((c) => c.id == categoryId)) {
              categoryId = cats.isEmpty ? 'other' : cats.first.id;
            }
          }),
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              gradient: active ? kTealGradient : null,
              borderRadius: BorderRadius.circular(999),
              boxShadow: active
                  ? [BoxShadow(color: kTeal.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))]
                  : null,
            ),
            child: Center(
              child: Text(label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : mutedColor(context),
                  )),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: lineColor(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(children: [seg('Expense', 'expense'), seg('Income', 'income')]),
    );
  }

  Widget _amountBox(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [softShadow(context)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6, right: 6),
            child: Text(Store.instance.currencySymbol.trim(),
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: mutedColor(context))),
          ),
          Text(_display,
              style: TextStyle(
                  fontSize: 38, fontWeight: FontWeight.w800, color: textColor(context))),
          Container(
            width: 2.5,
            height: 34,
            margin: const EdgeInsets.only(left: 3, bottom: 4),
            color: kTeal,
          ),
        ],
      ),
    );
  }

  Widget _keypad(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '<'];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.35,
      children: keys.map((k) {
        return InkWell(
          onTap: () => _pressKey(k),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: cardColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: lineColor(context)),
            ),
            child: Center(
              child: k == '<'
                  ? Icon(Icons.backspace_outlined, size: 18, color: textColor(context))
                  : Text(k,
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700, color: textColor(context))),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _categoryGrid(BuildContext context, List<ExpenseCategory> cats) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 6,
      childAspectRatio: 1.02,
      children: cats.map((c) {
        final selected = c.id == categoryId;
        return GestureDetector(
          onTap: () => setState(() => categoryId = c.id),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: c.color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? c.color : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: Icon(c.icon, color: c.color, size: 24),
              ),
              const SizedBox(height: 6),
              Text(c.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: textColor(context),
                  )),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _dateRow(BuildContext context) {
    return GestureDetector(
      onTap: _pickDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: lineColor(context)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Date',
                      style: TextStyle(fontSize: 12, color: mutedColor(context))),
                  const SizedBox(height: 2),
                  Text(dateTimeLabel(date),
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: textColor(context))),
                ],
              ),
            ),
            Icon(Icons.calendar_today_outlined, size: 18, color: mutedColor(context)),
          ],
        ),
      ),
    );
  }

  Widget _noteField(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lineColor(context)),
      ),
      child: TextField(
        controller: noteCtrl,
        maxLength: 60,
        style: TextStyle(fontSize: 15, color: textColor(context)),
        decoration: InputDecoration(
          labelText: 'Note',
          counterText: '',
          labelStyle: TextStyle(color: mutedColor(context), fontSize: 14),
          border: InputBorder.none,
          suffixIcon: Icon(Icons.edit_outlined, size: 18, color: mutedColor(context)),
        ),
      ),
    );
  }

  Widget _paymentChips(BuildContext context) {
    const options = [
      ['cash', 'Cash', Icons.payments_outlined],
      ['card', 'Card', Icons.credit_card],
      ['bank', 'Bank Transfer', Icons.account_balance_outlined],
    ];
    return Wrap(
      spacing: 8,
      children: options.map((o) {
        final key = o[0] as String;
        final active = method == key;
        return GestureDetector(
          onTap: () => setState(() => method = key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: active ? kTeal : cardColor(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: active ? kTeal : lineColor(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(o[2] as IconData, size: 16, color: active ? Colors.white : textColor(context)),
                const SizedBox(width: 6),
                Text(o[1] as String,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : textColor(context),
                    )),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
