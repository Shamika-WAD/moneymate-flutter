import 'package:flutter/material.dart';

/// ExpenseCategory icon registry (keeps JSON portable - we store the key, not the IconData).
const Map<String, IconData> kCatIcons = {
  'fork': Icons.restaurant,
  'bus': Icons.directions_bus,
  'cart': Icons.shopping_cart,
  'receipt': Icons.receipt_long,
  'bag': Icons.shopping_bag,
  'ticket': Icons.confirmation_number,
  'cross': Icons.medical_services,
  'dots': Icons.more_horiz,
  'banknote': Icons.payments,
  'briefcase': Icons.work,
  'bank': Icons.account_balance,
  'gift': Icons.card_giftcard,
};

class ExpenseCategory {
  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.isIncome,
    this.builtin = true,
  });

  final String id;
  final String name;
  final String iconKey;
  final int colorValue;
  final bool isIncome;
  final bool builtin;

  IconData get icon => kCatIcons[iconKey] ?? Icons.more_horiz;
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': iconKey,
        'color': colorValue,
        'isIncome': isIncome,
        'builtin': builtin,
      };

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Other',
        iconKey: j['icon'] as String? ?? 'dots',
        colorValue: (j['color'] as num?)?.toInt() ?? 0xFF64748B,
        isIncome: j['isIncome'] == true,
        builtin: j['builtin'] == true,
      );
}

class Txn {
  const Txn({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.note,
    required this.date,
    required this.method,
  });

  final String id;
  final String type; // 'expense' | 'income'
  final double amount;
  final String categoryId;
  final String note;
  final DateTime date;
  final String method; // cash | card | bank

  bool get isIncome => type == 'income';

  Txn copyWith({
    String? type,
    double? amount,
    String? categoryId,
    String? note,
    DateTime? date,
    String? method,
  }) =>
      Txn(
        id: id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        note: note ?? this.note,
        date: date ?? this.date,
        method: method ?? this.method,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'amount': amount,
        'categoryId': categoryId,
        'note': note,
        'date': date.toIso8601String(),
        'method': method,
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'] as String,
        type: j['type'] as String? ?? 'expense',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        categoryId: j['categoryId'] as String? ?? 'other',
        note: j['note'] as String? ?? '',
        date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
        method: j['method'] as String? ?? 'cash',
      );
}

class CatTotal {
  const CatTotal(this.cat, this.total);
  final ExpenseCategory cat;
  final double total;
}
