import 'api.dart';

/// Akun uang virtual (buku catatan sendiri di server, bukan paper trading broker). Akun terikat ke
/// client_id perangkat, yang dikirim lewat header supaya tidak masuk URL.
class Paper {
  static Map<String, String> get _auth => {'X-Client-Id': Api.client_id};

  static Future<Map<String, dynamic>> account() async =>
      await Api.get('/paper/account', null, _auth) as Map<String, dynamic>;

  static Future<List<dynamic>> orders() async =>
      (await Api.get('/paper/orders', null, _auth) as Map<String, dynamic>)['orders'] as List;

  static Future<List<dynamic>> trades() async =>
      (await Api.get('/paper/trades', null, _auth) as Map<String, dynamic>)['trades'] as List;

  static Future<Map<String, dynamic>> place(Map<String, dynamic> body) async =>
      await Api.post('/paper/orders', body, _auth) as Map<String, dynamic>;

  static Future<void> cancel(String id) async {
    await Api.post('/paper/orders/$id/cancel', {}, _auth);
  }

  /// Posisi untuk simulator: nilai dalam USD, terbesar dulu, paling banyak [limit] saham (batas simulasi).
  static List<(String, double)> simulator_holdings(List<dynamic> positions, {int limit = 10, Map<String, double>? prices}) {
    final rows = [
      for (final position in positions)
        (
          position['ticker'] as String,
          (prices?[position['ticker']] ?? (position['price'] as num).toDouble()) * (position['qty'] as num),
        ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final row in rows.take(limit)) (row.$1, double.parse(row.$2.toStringAsFixed(2)))];
  }
}
