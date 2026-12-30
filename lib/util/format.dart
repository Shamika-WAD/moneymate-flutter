const List<String> kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const List<String> kMonthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String pad2(int n) => n.toString().padLeft(2, '0');

/// 48750 -> "48,750" · 1234.5 -> "1,234.50"
String fmtAmount(num v) {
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

String monthKey(DateTime d) => '${d.year}-${pad2(d.month)}';

String monthLabel(DateTime d) => '${kMonthNames[d.month - 1]} ${d.year}';

String dayKey(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

String dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(d.year, d.month, d.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${kMonthShort[d.month - 1]} ${d.day}';
}

String timeLabel(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour >= 12 ? 'PM' : 'AM';
  return '$h:${pad2(d.minute)} $ap';
}

String dateTimeLabel(DateTime d) => '${dayLabel(d)}, ${timeLabel(d)}';

String weekdayShort(int weekday) => const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday - 1];

int percentOf(num a, num b) => b <= 0 ? 0 : (a / b * 100).round();

/// Used for the budget progress so 48.75% reads as the template's 48%.
int percentFloor(num a, num b) => b <= 0 ? 0 : (a / b * 100).floor();
