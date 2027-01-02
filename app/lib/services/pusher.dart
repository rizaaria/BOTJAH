import 'package:flutter/foundation.dart';
import 'account.dart';

/// Membangunkan HP teman lewat perantara BOTJAH (server/ai, /kirim) dan Firebase Cloud Messaging.
/// Isinya sudah terenkripsi dari HP ke HP: perantara dan Google hanya melihat byte acak.
class Pusher {
  Pusher(this.account, this.url);
  final Account account;
  final String? Function() url;
  DateTime _rest = DateTime(2000);

  /// false: alamatnya sudah tidak berlaku. Kesalahan lain dilempar supaya dicoba lagi.
  Future<bool> call(String to, String data) async {
    final u = url();
    if (u == null || !account.ready || DateTime.now().isBefore(_rest)) return true;
    final r = await account.send('POST', '$u/kirim', auth: true, json: {'ke': to, 'd': data});
    switch (r.statusCode) {
      case 200:
        return true;
      case 410:
        return false;
      case 404 || 503: // perantara belum dipasangi Firebase
        _rest = DateTime.now().add(const Duration(hours: 1));
        return true;
      case 429:
        _rest = DateTime.now().add(const Duration(minutes: 1));
        return true;
    }
    debugPrint('[Dorong] ${r.statusCode}');
    throw AccountException('${r.statusCode}');
  }
}
