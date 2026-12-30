import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

const List<ExpenseCategory> kBuiltinCategories = [
  ExpenseCategory(id: 'food', name: 'Food & Dining', iconKey: 'fork', colorValue: 0xFFF97316, isIncome: false),
  ExpenseCategory(id: 'transport', name: 'Transport', iconKey: 'bus', colorValue: 0xFF2563EB, isIncome: false),
  ExpenseCategory(id: 'groceries', name: 'Groceries', iconKey: 'cart', colorValue: 0xFF22C55E, isIncome: false),
  ExpenseCategory(id: 'bills', name: 'Bills', iconKey: 'receipt', colorValue: 0xFF7C3AED, isIncome: false),
  ExpenseCategory(id: 'shopping', name: 'Shopping', iconKey: 'bag', colorValue: 0xFFEC4899, isIncome: false),
  ExpenseCategory(id: 'entertainment', name: 'Entertainment', iconKey: 'ticket', colorValue: 0xFFEAB308, isIncome: false),
  ExpenseCategory(id: 'health', name: 'Health', iconKey: 'cross', colorValue: 0xFFEF4444, isIncome: false),
  ExpenseCategory(id: 'other', name: 'Other', iconKey: 'dots', colorValue: 0xFF64748B, isIncome: false),
  ExpenseCategory(id: 'salary', name: 'Salary', iconKey: 'banknote', colorValue: 0xFF16A34A, isIncome: true),
  ExpenseCategory(id: 'freelance', name: 'Freelance', iconKey: 'briefcase', colorValue: 0xFF0EA5E9, isIncome: true),
  ExpenseCategory(id: 'business', name: 'Business', iconKey: 'bank', colorValue: 0xFF8B5CF6, isIncome: true),
  ExpenseCategory(id: 'gift', name: 'Gift', iconKey: 'gift', colorValue: 0xFFF43F5E, isIncome: true),
];

const Map<String, String> kCurrencySymbols = {
  'LKR': 'LKR ',
  'USD': r'$',
  'EUR': '€',
  'INR': '₹',
  'GBP': '£',
};

/// Single reactive source of truth for the whole app.
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const String storageKey = 'moneymate.v1';

  SharedPreferences? _prefs;
  bool loaded = false;

  bool onboarded = false;
  String name = 'Nimal Perera';
  String email = 'nimal.perera@email.com';
  String currency = 'LKR';
  double budget = 100000;
  bool notifications = true;
  bool darkMode = false;
  String language = 'English';
  String? pin;
  List<ExpenseCategory> categories = List<ExpenseCategory>.from(kBuiltinCategories);
  List<Txn> transactions = [];
  Map<String, bool> widget = {
    'spent': true,
    'remaining': false,
    'progress': true,
    'daysLeft': false,
    'today': false,
    'topCat': false,
    'lastTxn': false,
    'balance': false,
  };

  // ---------------------------------------------------------------- load/save
  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs?.getString(storageKey);
    if (raw != null) {
      try {
        _apply(jsonDecode(raw) as Map<String, dynamic>);
        loaded = true;
        notifyListeners();
        return;
      } catch (_) {
        // corrupt payload -> fall back to a fresh demo dataset
      }
    }
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    transactions = seedTransactions();
    loaded = true;
    await save();
    notifyListeners();
  }

  void _apply(Map<String, dynamic> j) {
    onboarded = j['onboarded'] == true;
    name = j['name'] as String? ?? 'Nimal Perera';
    email = j['email'] as String? ?? '';
    currency = j['currency'] as String? ?? 'LKR';
    budget = (j['budget'] as num?)?.toDouble() ?? 100000;
    notifications = j['notifications'] != false;
    darkMode = j['darkMode'] == true;
    language = j['language'] as String? ?? 'English';
    pin = j['pin'] as String?;
    final cats = j['categories'];
    if (cats is List && cats.isNotEmpty) {
      categories = cats.map((e) => ExpenseCategory.fromJson(e as Map<String, dynamic>)).toList();
    } else {
      categories = List<ExpenseCategory>.from(kBuiltinCategories);
    }
    final tx = j['transactions'];
    transactions = tx is List
        ? tx.map((e) => Txn.fromJson(e as Map<String, dynamic>)).toList()
        : <Txn>[];
    final w = j['widget'];
    if (w is Map) {
      widget = {
        for (final entry in widget.entries)
          entry.key: w[entry.key] == true || (entry.key == 'spent'),
      };
      widget['spent'] = true;
    }
  }

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'name': name,
        'email': email,
        'currency': currency,
        'budget': budget,
        'notifications': notifications,
        'darkMode': darkMode,
        'language': language,
        'pin': pin,
        'categories': categories.map((c) => c.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'widget': widget,
      };

  Future<void> save() async {
    try {
      await _prefs?.setString(storageKey, jsonEncode(toJson()));
    } catch (_) {
      // storage full / unavailable - keep working in memory
    }
  }

  /// Replace everything with a previously exported JSON payload.
  void restoreJson(Map<String, dynamic> j) {
    _apply(j);
    notifyListeners();
    save();
  }

  void resetDemoData() {
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    transactions = seedTransactions();
    onboarded = true;
    budget = 100000;
    notifyListeners();
    save();
  }

  // ---------------------------------------------------------------- settings
  void update(void Function() change) {
    change();
    notifyListeners();
    save();
  }

  String get currencySymbol => kCurrencySymbols[currency] ?? 'LKR ';

  String money(num v) => '$currencySymbol${fmtAmountLocal(v)}';

  // ---------------------------------------------------------------- queries
  ExpenseCategory catById(String id) => categories.firstWhere(
        (c) => c.id == id,
        orElse: () => const ExpenseCategory(
            id: 'other', name: 'Other', iconKey: 'dots', colorValue: 0xFF64748B, isIncome: false),
      );

  List<Txn> txnsOfMonth(DateTime month) => transactions
      .where((t) => t.date.year == month.year && t.date.month == month.month)
      .toList();

  List<Txn> txnsOfDay(DateTime day) => transactions
      .where((t) =>
          t.date.year == day.year && t.date.month == day.month && t.date.day == day.day)
      .toList();

  double sumOf(Iterable<Txn> list, [String? type]) => list
      .where((t) => type == null || t.type == type)
      .fold(0.0, (sum, t) => sum + t.amount);

  List<CatTotal> byCategory(Iterable<Txn> list) {
    final Map<String, double> map = {};
    for (final t in list.where((t) => t.type == 'expense')) {
      map[t.categoryId] = (map[t.categoryId] ?? 0) + t.amount;
    }
    final out = map.entries.map((e) => CatTotal(catById(e.key), e.value)).toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  double get monthSpent => sumOf(txnsOfMonth(DateTime.now()), 'expense');
  double get monthIncome => sumOf(txnsOfMonth(DateTime.now()), 'income');

  int get daysLeftInMonth {
    final now = DateTime.now();
    final last = DateTime(now.year, now.month + 1, 0).day;
    return last - now.day;
  }

  List<Txn> get sortedDesc =>
      transactions.toList()..sort((a, b) => b.date.compareTo(a.date));

  Txn? get lastTxn => sortedDesc.isEmpty ? null : sortedDesc.first;

  // ---------------------------------------------------------------- mutations
  void addTxn(Txn t) {
    transactions.add(t);
    notifyListeners();
    save();
  }

  void replaceTxn(Txn t) {
    final i = transactions.indexWhere((e) => e.id == t.id);
    if (i >= 0) transactions[i] = t;
    notifyListeners();
    save();
  }

  void deleteTxn(String id) {
    transactions.removeWhere((t) => t.id == id);
    notifyListeners();
    save();
  }

  void deleteCategory(String id) {
    categories.removeWhere((c) => c.id == id);
    for (var i = 0; i < transactions.length; i++) {
      if (transactions[i].categoryId == id) {
        transactions[i] = transactions[i].copyWith(categoryId: 'other');
      }
    }
    notifyListeners();
    save();
  }

  void addCategory(ExpenseCategory c) {
    categories.add(c);
    notifyListeners();
    save();
  }
}

/// Local copy of the comma formatter so the store has no import cycle.
String fmtAmountLocal(num v) {
  final negative = v < 0;
  final a = v.abs();
  final isInt = (a - a.roundToDouble()).abs() < 0.005;
  final raw = isInt ? a.toStringAsFixed(0) : a.toStringAsFixed(2);
  final parts = raw.split('.');
  final digits = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  var out = buf.toString();
  if (parts.length > 1) out = '$out.${parts[1]}';
  return negative ? '-$out' : out;
}

// -------------------------------------------------------------------- seeding
/// Demo dataset that reproduces the template numbers:
/// LKR 48,750 spent of a LKR 100,000 budget, Food 18,200 (37%), Transport 8,450 (17%),
/// Groceries 7,900 (16%), Bills 6,800 (14%), plus LKR 150,000 income.
List<Txn> seedTransactions() {
  final now = DateTime.now();
  final list = <Txn>[];
  var seq = 0;

  void push(String type, String cat, double amount, String note, DateTime date, String method) {
    list.add(Txn(
      id: 'seed-${seq++}',
      type: type,
      amount: amount,
      categoryId: cat,
      note: note,
      date: date,
      method: method,
    ));
  }

  DateTime todayAt(int h, int m) => DateTime(now.year, now.month, now.day, h, m);

  DateTime spread(int i, int n) {
    final maxDay = now.day - 2 < 1 ? 1 : now.day - 2;
    final day = 1 + ((i / (n - 1 <= 0 ? 1 : n - 1)) * (maxDay - 1)).round();
    return DateTime(now.year, now.month, day, 9 + (i % 9), (i * 7) % 60);
  }

  // today (matches the template)
  push('expense', 'food', 1850, "Lunch at Pedro's", todayAt(12, 45), 'card');
  push('expense', 'transport', 200, 'Bus fare', todayAt(8, 20), 'cash');
  push('expense', 'groceries', 2900, 'Keells Super', todayAt(10, 15), 'card');
  // yesterday
  final yest = todayAt(18, 30).subtract(const Duration(days: 1));
  push('expense', 'bills', 1450, 'Dialog Mobile Recharge', yest, 'card');

  // Food & Dining -> 18,200 total
  final food = <List<Object>>[
    [2450.0, 'Hotel Alakamanda'],
    [1200.0, 'Rice & Curry'],
    [980.0, 'Coffee at Barista'],
    [1650.0, 'Dinner at Monarch'],
    [2200.0, 'Family dinner'],
    [3100.0, 'Lunch out'],
    [1450.0, 'Short eats'],
    [3320.0, 'Weekend dinner out'],
  ];
  for (var i = 0; i < food.length; i++) {
    push('expense', 'food', food[i][0] as double, food[i][1] as String, spread(i, food.length),
        i.isEven ? 'card' : 'cash');
  }

  // Transport -> 8,450
  final transport = <List<Object>>[
    [450.0, 'Three-wheeler fare'],
    [380.0, 'Bus to Colombo'],
    [1200.0, 'Fuel'],
    [650.0, 'PickMe ride'],
    [900.0, 'Fuel'],
    [320.0, 'Bus fare'],
    [2100.0, 'Fuel top-up'],
    [1450.0, 'Train ticket'],
    [800.0, 'PickMe ride'],
  ];
  for (var i = 0; i < transport.length; i++) {
    push('expense', 'transport', transport[i][0] as double, transport[i][1] as String,
        spread(i, transport.length), 'cash');
  }

  // Groceries -> 7,900
  final groc = <List<Object>>[
    [1850.0, 'Cargills Food City'],
    [1250.0, 'Arpico Super'],
    [900.0, 'Vegetable market'],
    [1000.0, 'Laugfs Super'],
  ];
  for (var i = 0; i < groc.length; i++) {
    push('expense', 'groceries', groc[i][0] as double, groc[i][1] as String, spread(i, groc.length),
        'card');
  }

  // Bills -> 6,800
  final bills = <List<Object>>[
    [2500.0, 'Electricity - CEB'],
    [1850.0, 'Water bill'],
    [1000.0, 'SLT broadband'],
  ];
  for (var i = 0; i < bills.length; i++) {
    push('expense', 'bills', bills[i][0] as double, bills[i][1] as String, spread(i, bills.length),
        'bank');
  }

  // Shopping / Entertainment / Health / Other -> 7,400
  push('expense', 'shopping', 3200, 'Clothing - ODEL', spread(1, 4), 'card');
  push('expense', 'entertainment', 1500, 'Movie tickets', spread(2, 4), 'card');
  push('expense', 'health', 950, 'Pharmacy', spread(3, 4), 'cash');
  push('expense', 'other', 1750, 'Miscellaneous', spread(4, 5), 'cash');

  // Income
  final salaryDay = now.day - 2 < 1 ? 1 : now.day - 2;
  push('income', 'salary', 150000, 'Monthly salary deposit',
      DateTime(now.year, now.month, salaryDay, 9, 0), 'bank');

  return list;
}
