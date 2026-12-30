import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

/// Single reactive source of truth.
///
/// v2 changes (auth update):
///  * no demo transactions on first run - a new account starts empty
///  * local storage is scoped per Firebase user id
///  * optional Firestore sync at users/{uid}/state/app  (last write wins)
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  SharedPreferences? _prefs;
  bool loaded = false;

  /// Firebase uid of the signed-in user. Null while signed out.
  String? uid;

  bool onboarded = true;
  String name = '';
  String email = '';
  String currency = 'LKR';
  double budget = 100000;
  bool notifications = true;
  bool darkMode = false;
  String language = 'English';
  bool roundAmounts = false;
  String? pin;
  bool cloudEnabled = true;
  DateTime? lastUpdated;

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

  /// 'idle' | 'syncing' | 'synced' | 'error' | 'off'
  String syncStatus = 'idle';
  String? syncError;
  DateTime? lastSyncedAt;

  /// What the last sync actually did:
  /// 'idle' | 'pulled' | 'pushed' | 'created' | 'uptodate' | 'off' | 'error'
  String lastSyncAction = 'idle';

  /// When this device last wrote to the cloud (local clock).
  DateTime? lastPushedAt;

  bool _dirtySinceSync = false;
  DateTime? _lastAutoSync;

  /// Cloud numbers from the last read, for the settings card.
  int cloudCount = 0;

  Timer? _pushTimer;

  static const Duration _clockSkew = Duration(seconds: 3);

  String get _prefsKey => 'moneymate.v1.${uid ?? 'local'}';

  // ------------------------------------------------------------ load / save
  /// Called by AuthGate whenever a (different) user signs in.
  Future<void> loadForUser(String userId) async {
    uid = userId;
    // Keep the name/email AuthGate just read from the signed-in account -
    // _apply() only overwrites them when the stored copy has real values.
    transactions = [];
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    budget = 100000;
    onboarded = true;
    loaded = false;
    lastUpdated = null; // force a fresh comparison with the cloud copy
    lastPushedAt = null;
    lastSyncAction = 'idle';
    _dirtySinceSync = false;
    cloudCount = 0;
    syncStatus = 'idle';
    syncError = null;

    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs?.getString(_prefsKey);
    if (raw != null) {
      try {
        _apply(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // corrupt payload -> start empty rather than crash
      }
    }
    loaded = true;
    notifyListeners();

    if (cloudEnabled) unawaited(syncNow());
  }

  /// Kept for compatibility with older call sites / tests.
  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    loaded = true;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> j) {
    onboarded = j['onboarded'] != false;
    final storedName = j['name'] as String? ?? '';
    if (storedName.trim().isNotEmpty) name = storedName;
    final storedEmail = j['email'] as String? ?? '';
    if (storedEmail.trim().isNotEmpty) email = storedEmail;
    currency = j['currency'] as String? ?? 'LKR';
    budget = (j['budget'] as num?)?.toDouble() ?? 100000;
    notifications = j['notifications'] != false;
    darkMode = j['darkMode'] == true;
    language = j['language'] as String? ?? 'English';
    roundAmounts = j['roundAmounts'] == true;
    pin = j['pin'] as String?;
    cloudEnabled = j['cloudEnabled'] != false;
    lastUpdated = DateTime.tryParse(j['updatedAt'] as String? ?? '');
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
          entry.key: w[entry.key] == true || entry.key == 'spent',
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
        'roundAmounts': roundAmounts,
        'pin': pin,
        'cloudEnabled': cloudEnabled,
        'updatedAt': (lastUpdated ?? DateTime.now()).toIso8601String(),
        'categories': categories.map((c) => c.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'widget': widget,
      };

  Future<void> save() async {
    lastUpdated = DateTime.now();
    try {
      await _prefs?.setString(_prefsKey, jsonEncode(toJson()));
    } catch (_) {
      // storage unavailable - keep working in memory
    }
    _dirtySinceSync = true;
    if (cloudEnabled && uid != null) _schedulePush();
    unawaited(pushHomeWidget());
  }

  void _schedulePush() {
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(milliseconds: 900), () => unawaited(pushToCloud()));
  }

  // ------------------------------------------------------------ cloud sync
  DocumentReference<Map<String, dynamic>>? get _docRef {
    final id = uid;
    if (id == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(id).collection('state').doc('app');
  }

  Future<void> pushToCloud() async {
    final ref = _docRef;
    if (ref == null || !cloudEnabled) return;
    syncStatus = 'syncing';
    notifyListeners();
    try {
      await ref.set({
        'payload': jsonEncode(toJson()),
        'updatedAt': FieldValue.serverTimestamp(),
        'email': email,
        'count': transactions.length,
      });
      syncStatus = 'synced';
      syncError = null;
      lastSyncedAt = DateTime.now();
      lastPushedAt = DateTime.now();
      _dirtySinceSync = false;
    } catch (e) {
      syncStatus = 'error';
      syncError = _readable(e);
    }
    notifyListeners();
  }

  /// Replaces the old one-way pull: a pull IS a two-way sync now.
  Future<void> pullFromCloud() => syncNow();

  /// Called when the app opens or returns to the foreground.
  /// Throttled so tab switches do not hammer Firestore.
  Future<void> autoSync() async {
    if (!cloudEnabled || uid == null) return;
    if (syncStatus == 'syncing') return;
    final now = DateTime.now();
    if (_lastAutoSync != null &&
        now.difference(_lastAutoSync!) < const Duration(seconds: 20)) {
      return;
    }
    _lastAutoSync = now;
    await syncNow();
  }

  /// The single Sync action: newest copy wins, both directions.
  ///
  ///  * cloud newer  -> download into this device
  ///  * this device newer (or cloud missing) -> upload
  ///  * never uploads an empty set over real cloud data
  Future<void> syncNow() async {
    if (!cloudEnabled) {
      syncStatus = 'off';
      lastSyncAction = 'off';
      syncError = null;
      notifyListeners();
      return;
    }
    final ref = _docRef;
    if (ref == null) {
      syncStatus = 'error';
      lastSyncAction = 'error';
      syncError = 'Not signed in on this device.';
      notifyListeners();
      return;
    }

    syncStatus = 'syncing';
    syncError = null;
    notifyListeners();

    try {
      final snap = await ref.get();
      if (!snap.exists) {
        await _pushAndMark('created');
        return;
      }

      final data = snap.data() ?? const <String, dynamic>{};
      final payload = data['payload'];
      final cloudAt = (data['updatedAt'] as Timestamp?)?.toDate();
      final cloudHasData = payload is String && payload.length > 2;
      cloudCount = (data['count'] as num?)?.toInt() ?? 0;

      DateTime? localMark = lastUpdated;
      if (lastPushedAt != null &&
          (localMark == null || lastPushedAt!.isAfter(localMark))) {
        localMark = lastPushedAt;
      }

      final bool localEmpty = transactions.isEmpty;
      final bool cloudNewer = cloudAt != null &&
          (localMark == null ||
              cloudAt.isAfter(localMark.add(_clockSkew)));

      final bool pull =
          cloudHasData && ((localEmpty && cloudCount > 0) || cloudNewer);

      if (pull) {
        await _applyPayload(payload, cloudAt);
        lastSyncAction = 'pulled';
        syncStatus = 'synced';
        syncError = null;
        lastSyncedAt = DateTime.now();
        notifyListeners();
        unawaited(pushHomeWidget());
        return;
      }

      if (_dirtySinceSync || lastPushedAt == null) {
        await _pushAndMark('pushed');
        return;
      }

      lastSyncAction = 'uptodate';
      syncStatus = 'synced';
      syncError = null;
      lastSyncedAt = DateTime.now();
      notifyListeners();
    } catch (e) {
      syncStatus = 'error';
      lastSyncAction = 'error';
      syncError = _readable(e);
      notifyListeners();
    }
  }

  Future<void> _pushAndMark(String action) async {
    await pushToCloud();
    if (syncStatus == 'synced') {
      lastSyncAction = action;
      lastPushedAt = DateTime.now();
      _dirtySinceSync = false;
    } else {
      lastSyncAction = 'error';
    }
    notifyListeners();
  }

  Future<void> _applyPayload(String payload, DateTime? cloudAt) async {
    _apply(jsonDecode(payload) as Map<String, dynamic>);
    lastUpdated = cloudAt ?? DateTime.now();
    _dirtySinceSync = false;
    try {
      await _prefs?.setString(_prefsKey, jsonEncode(toJson()));
    } catch (_) {}
    notifyListeners();
  }

  /// Turns Firebase error codes into something a person can act on.
  String _readable(Object e) {
    final s = e.toString();
    if (s.contains('permission-denied')) {
      return 'Firestore rules blocked this device — publish the '
          'users/{uid}/{document=**} rule (see firestore.rules).';
    }
    if (s.contains('unavailable') ||
        s.contains('network') ||
        s.contains('UnknownHost')) {
      return 'No internet right now — this device keeps working offline and '
          'syncs when you are back online.';
    }
    if (s.contains('not-found') || s.contains('NOT_FOUND')) {
      return 'No Firestore database in the project yet — create it in the '
          'Firebase console.';
    }
    if (s.contains('unauthenticated')) {
      return 'Sign-in expired — sign out and back in.';
    }
    return s;
  }

  /// One-line summary for Settings.
  String get syncHeadline {
    switch (lastSyncAction) {
      case 'pulled':
        return 'Synced — newest data came from the cloud';
      case 'pushed':
        return 'Synced — this device uploaded its changes';
      case 'created':
        return 'Synced — cloud copy created';
      case 'uptodate':
        return 'Already up to date';
      case 'off':
        return 'Cloud sync is off (this device only)';
      case 'error':
        return 'Sync failed';
      default:
        if (syncStatus == 'syncing') return 'Syncing…';
        return cloudEnabled ? 'Not synced yet' : 'Cloud sync is off (this device only)';
    }
  }

  /// Second line: the numbers that prove both sides match.
  String get syncDetail {
    final local = transactions.length;
    if (uid == null) return 'Sign in to sync between your devices.';
    final id = uid!.length > 8 ? uid!.substring(0, 8) : uid!;
    final when = lastSyncedAt == null
        ? 'never'
        : '${lastSyncedAt!.hour.toString().padLeft(2, '0')}:'
            '${lastSyncedAt!.minute.toString().padLeft(2, '0')}';
    return 'This device $local · Cloud $cloudCount · last sync $when · '
        'user $id…';
  }

  // ------------------------------------------------ Android home-screen widget
  static const MethodChannel _widgetChannel =
      MethodChannel('lk.moneymate.app/widget');

  static const List<String> _kMonths = <String>[
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Copies the numbers the home-screen widget shows into shared preferences and
  /// asks the native widget to redraw. Safe to call often; never throws.
  Future<void> pushHomeWidget() async {
    if (!_isAndroid) return;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final now = DateTime.now();
      final spent = sumOf(txnsOfMonth(now), 'expense');
      final left = budget - spent;
      final pct = budget <= 0 ? 0.0 : (spent / budget).clamp(0.0, 1.0);

      await prefs.setString('moneymate.widget.spent', money(spent));
      await prefs.setString(
          'moneymate.widget.spentLabel', 'Spent in ${_kMonths[now.month - 1]}');
      await prefs.setString('moneymate.widget.left', money(left));
      await prefs.setString(
          'moneymate.widget.leftLabel', left < 0 ? 'Over budget' : 'Left to spend');
      await prefs.setString('moneymate.widget.progress', '${(pct * 1000).round()}');
      await _writeWidgetRows(prefs, now);

      await _widgetChannel.invokeMethod<int>('update');
    } catch (_) {
      // widget not added / channel unavailable - never break saving
    }
  }

  // ------------------------------------------- widget content (v12)
  /// How many lines the widget may show. The native side trims this further to
  /// whatever physically fits the size the widget has been dragged to.
  int widgetRows = 4;

  static const List<String> kWidgetOrder = [
    'spent',
    'remaining',
    'daysLeft',
    'today',
    'topCat',
    'lastTxn',
    'balance',
  ];

  static const Map<String, String> kWidgetShortLabels = {
    'spent': 'Spent',
    'remaining': 'Remaining',
    'daysLeft': 'Days left',
    'today': 'Today',
    'topCat': 'Top category',
    'lastTxn': 'Last',
    'balance': 'Balance',
  };

  /// Exactly what the native widget draws: label/value pairs for the enabled
  /// items, capped to [widgetRows]. The settings sheet uses the same list, so
  /// the preview and the real widget cannot drift apart.
  List<List<String>> widgetContent({DateTime? at}) {
    final now = at ?? DateTime.now();
    final month = txnsOfMonth(now);
    final spent = sumOf(month, 'expense');
    final income = sumOf(month, 'income');

    final rows = <List<String>>[];
    for (final key in kWidgetOrder) {
      if (widget[key] != true) continue;
      String? value;
      if (key == 'spent') {
        value = money(spent);
      } else if (key == 'remaining') {
        value = money(budget - spent);
      } else if (key == 'daysLeft') {
        value = '$daysLeftInMonth';
      } else if (key == 'today') {
        value = money(sumOf(txnsOfDay(now), 'expense'));
      } else if (key == 'topCat') {
        final top = byCategory(month);
        value = top.isEmpty ? '-' : top.first.cat.name;
      } else if (key == 'lastTxn') {
        final last = lastTxn;
        value = last == null
            ? '-'
            : '${last.note.isEmpty ? catById(last.categoryId).name : last.note} · ${money(last.amount)}';
      } else if (key == 'balance') {
        value = money(income - spent);
      }
      if (value != null) rows.add([kWidgetShortLabels[key] ?? key, value]);
    }
    if (rows.isEmpty) rows.add(['Spent', money(spent)]);
    return rows.take(widgetRows.clamp(1, 8).toInt()).toList();
  }

  /// 0..1000 for the progress bar, or null when the bar is switched off.
  int? get widgetProgressValue {
    if (widget['progress'] != true) return null;
    final spent = sumOf(txnsOfMonth(DateTime.now()), 'expense');
    if (budget <= 0) return 0;
    return ((spent / budget).clamp(0.0, 1.0) * 1000).round();
  }

  /// Writes the JSON row list and header the native widget reads.
  Future<void> _writeWidgetRows(SharedPreferences prefs, DateTime now) async {
    final rows = widgetContent(at: now);
    final progress = widgetProgressValue;
    await prefs.setString('moneymate.widget.ready', '1');
    await prefs.setString('moneymate.widget.title', _kMonths[now.month - 1]);
    await prefs.setString('moneymate.widget.budget', money(budget));
    await prefs.setString('moneymate.widget.rows',
        jsonEncode([for (final r in rows) {'l': r[0], 'v': r[1]}]));
    await prefs.setString(
        'moneymate.widget.showProgress', progress == null ? '0' : '1');
    await prefs.setString('moneymate.widget.progress', '${progress ?? 0}');
  }  /// Asks the launcher to pin the widget to the home screen.
  /// Returns false on web, iOS and launchers without pin support.
  Future<bool> pinHomeWidget() async {
    if (!_isAndroid) return false;
    try {
      final ok = await _widgetChannel.invokeMethod<bool>('pin');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Reads the cloud copy without changing anything (used by the sync dialog).
  Future<CloudInfo> fetchCloudInfo() async {
    final ref = _docRef;
    if (ref == null) {
      return const CloudInfo(exists: false, error: 'Not signed in.');
    }
    try {
      final snap = await ref.get();
      if (!snap.exists) return const CloudInfo(exists: false);
      final data = snap.data() ?? {};
      final payload = data['payload'];
      return CloudInfo(
        exists: true,
        updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
        count: (data['count'] as num?)?.toInt() ?? -1,
        bytes: payload is String ? payload.length : 0,
      );
    } catch (e) {
      return CloudInfo(exists: false, error: e.toString());
    }
  }

  /// Path of the Firestore document this account syncs to.
  String get cloudDocPath => 'users/${uid ?? '—'}/state/app';

  /// Always uploads this device's data (ignores timestamps).
  Future<void> forcePush() async {
    if (uid == null) {
      syncStatus = 'error';
      syncError = 'Not signed in.';
      notifyListeners();
      return;
    }
    await pushToCloud();
  }

  /// Always replaces this device with the cloud copy (ignores timestamps).
  Future<void> forcePull() async {
    final ref = _docRef;
    if (ref == null) {
      syncStatus = 'error';
      syncError = 'Not signed in.';
      notifyListeners();
      return;
    }
    syncStatus = 'syncing';
    notifyListeners();
    try {
      final snap = await ref.get();
      if (!snap.exists) {
        // Nothing in the cloud yet - the local copy is the truth.
        await pushToCloud();
        return;
      }
      final data = snap.data() ?? {};
      final payload = data['payload'];
      if (payload is String) {
        _apply(jsonDecode(payload) as Map<String, dynamic>);
        lastUpdated = (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
        await _prefs?.setString(_prefsKey, jsonEncode(toJson()));
      }
      syncStatus = 'synced';
      syncError = null;
      lastSyncedAt = DateTime.now();
    } catch (e) {
      syncStatus = 'error';
      syncError = e.toString();
    }
    notifyListeners();
  }

  /// Wipes the in-memory session so the next sign-in starts clean.
  void clearSession() {
    _pushTimer?.cancel();
    uid = null;
    name = '';
    email = '';
    transactions = [];
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    budget = 100000;
    pin = null;
    syncStatus = 'idle';
    lastSyncedAt = null;
    loaded = false;
    notifyListeners();
  }

  // ------------------------------------------------------------ settings
  void update(void Function() change) {
    change();
    notifyListeners();
    save();
  }

  String get currencySymbol => kCurrencySymbols[currency] ?? 'LKR ';
  String money(num v) {
    final value = roundAmounts ? v.roundToDouble() : v;
    return '$currencySymbol${fmtAmountLocal(value)}';
  }

  // ------------------------------------------------------------ queries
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

  bool get isEmpty => transactions.isEmpty;

  // ------------------------------------------------------------ mutations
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

  // ------------------------------------------------------------ data tools
  void restoreJson(Map<String, dynamic> j) {
    _apply(j);
    notifyListeners();
    save();
  }

  /// Deletes every transaction and custom category for the signed-in user.
  void deleteAllData() {
    transactions = [];
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    budget = 100000;
    notifyListeners();
    save();
    // Overwrite the cloud copy right away instead of waiting for the debounce,
    // so "delete everything" is not undone by a pull from another device.
    if (cloudEnabled && uid != null) {
      unawaited(pushToCloud());
    }
  }

  /// Opt-in demo content (Settings -> Backup & Restore -> Load sample data).
  void loadSampleData() {
    categories = List<ExpenseCategory>.from(kBuiltinCategories);
    transactions = seedTransactions();
    budget = 100000;
    notifyListeners();
    save();
  }

  /// Backwards compatibility with the old name.
  void resetDemoData() => loadSampleData();
}

/// Local comma formatter (kept here so the store has no import cycle).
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

// -------------------------------------------------------------------- sample
/// Optional demo dataset (only used if the user asks for sample data).
List<Txn> seedTransactions() {
  final now = DateTime.now();
  final list = <Txn>[];
  var seq = 0;

  void push(String type, String cat, double amount, String note, DateTime date, String method) {
    list.add(Txn(
      id: 'sample-${seq++}',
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

  push('expense', 'food', 1850, "Lunch at Pedro's", todayAt(12, 45), 'card');
  push('expense', 'transport', 200, 'Bus fare', todayAt(8, 20), 'cash');
  push('expense', 'groceries', 2900, 'Keells Super', todayAt(10, 15), 'card');
  push('expense', 'bills', 1450, 'Dialog Mobile Recharge',
      todayAt(18, 30).subtract(const Duration(days: 1)), 'card');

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

  final bills = <List<Object>>[
    [2500.0, 'Electricity - CEB'],
    [1850.0, 'Water bill'],
    [1000.0, 'SLT broadband'],
  ];
  for (var i = 0; i < bills.length; i++) {
    push('expense', 'bills', bills[i][0] as double, bills[i][1] as String, spread(i, bills.length),
        'bank');
  }

  push('expense', 'shopping', 3200, 'Clothing - ODEL', spread(1, 4), 'card');
  push('expense', 'entertainment', 1500, 'Movie tickets', spread(2, 4), 'card');
  push('expense', 'health', 950, 'Pharmacy', spread(3, 4), 'cash');
  push('expense', 'other', 1750, 'Miscellaneous', spread(4, 5), 'cash');

  final salaryDay = now.day - 2 < 1 ? 1 : now.day - 2;
  push('income', 'salary', 150000, 'Monthly salary deposit',
      DateTime(now.year, now.month, salaryDay, 9, 0), 'bank');

  return list;
}

/// What currently sits in Firestore for this account.
class CloudInfo {
  const CloudInfo({
    required this.exists,
    this.updatedAt,
    this.count = 0,
    this.bytes = 0,
    this.error,
  });

  final bool exists;
  final DateTime? updatedAt;
  final int count;
  final int bytes;
  final String? error;
}
