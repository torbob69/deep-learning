// Format angka gaya Inggris: 1,234.56
String number(num value, [int digits = 2]) {
  final fixed = value.abs().toStringAsFixed(digits);
  final parts = fixed.split('.');
  final grouped = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final sign = value < 0 && double.parse(fixed) != 0 ? '−' : '';
  return '$sign$grouped${digits > 0 ? '.${parts[1]}' : ''}';
}

String usd(num value, [int digits = 2]) => '\$${number(value, digits)}';

String percent(num fraction, [int digits = 1]) => '${number(fraction * 100, digits)}%';

String score(num value) => '${value >= 0.005 ? '+' : ''}${number(value)}';

/// Menerima "5000", "5,000" dan "185.5". Koma yang bukan pemisah ribuan ditolak, bukan ditebak.
double? parse_amount(String text) {
  var clean = text.trim().replaceAll(r'$', '').replaceAll(' ', '');
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(clean)) clean = clean.replaceAll(',', '');
  final value = double.tryParse(clean);
  return value != null && value.isFinite && value > 0 ? value : null;
}

String articles(num count) => '$count ${count == 1 ? 'article' : 'articles'}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String date_label(String? iso) {
  if (iso == null) return '-';
  final day = DateTime.parse(iso);
  return '${_days[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]} ${day.year}';
}

/// "4 Dec": untuk sumbu grafik dan keterangan yang tidak butuh tahun.
String short_date(String? iso) {
  if (iso == null) return '-';
  final day = DateTime.parse(iso);
  return '${day.day} ${_months[day.month - 1]}';
}

String time_wib(String? iso) {
  if (iso == null) return '-';
  final time = DateTime.parse(iso).toUtc().add(const Duration(hours: 7));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.day} ${_months[time.month - 1]} ${two(time.hour)}:${two(time.minute)} WIB';
}

/// 09:00 New York dalam WIB: 20:00 saat daylight saving AS, selain itu 21:00.
String forecast_hour_wib(String iso) {
  final day = DateTime.parse(iso);
  DateTime sunday(int month, int nth) {
    final first = DateTime(day.year, month, 1);
    return DateTime(day.year, month, 1 + (7 - first.weekday) % 7 + 7 * (nth - 1));
  }

  final date = DateTime(day.year, day.month, day.day);
  final is_dst = !date.isBefore(sunday(3, 2)) && date.isBefore(sunday(11, 1));
  return is_dst ? '20:00' : '21:00';
}
