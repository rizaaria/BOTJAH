import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import '../lang.dart';

/// Kode sama dengan OtaReply di firmware (OtaManager.h). 0 = dari sisi aplikasi.
class OtaError implements Exception {
  const OtaError(this.code);
  final int code;

  String get message => switch (code) {
        0x81 => tr('Berkasnya tidak sah, jadi ditolak BOTJAH.', 'The file is not genuine, so BOTJAH rejected it.'),
        0x82 => tr('BOTJAH sudah memakai versi ini atau yang lebih baru.', 'BOTJAH already has this version or a newer one.'),
        0x83 => tr('Baterai BOTJAH kurang dari 30%. Isi dulu, lalu coba lagi.', 'BOTJAH\'s battery is below 30%. Charge it first, then try again.'),
        0x84 || 0x86 => tr('BOTJAH gagal menyimpan firmware. Versi lama tetap dipakai.', 'BOTJAH could not save the firmware. The old version is still in use.'),
        0x85 => tr('Berkasnya rusak saat dikirim. Versi lama tetap dipakai, coba lagi.', 'The file was damaged while sending. The old version is still in use, try again.'),
        0x88 => tr('Alarm sebentar lagi berbunyi. Coba lagi sesudahnya.', 'An alarm is about to ring. Try again after it.'),
        _ => tr('Sambungan terputus. Versi lama tetap dipakai. Dekatkan HP, lalu coba lagi.', 'Connection lost. The old version is still in use. Bring your phone closer, then try again.'),
      };
  @override
  String toString() => 'OtaError($code)';
}

/// Mengirim paket firmware per blok 4 KB dan menunggu jawaban alat tiap blok.
/// Terpisah dari Bluetooth supaya bisa diuji tanpa alat.
class OtaSender {
  OtaSender({required this.control, required this.data, required this.replies, this.chunk = 240, this.wait = const Duration(seconds: 4)});
  static const header = 108, block = 4096;
  final Future<void> Function(List<int>) control, data;
  final Stream<List<int>> replies;
  final int chunk;
  final Duration wait;

  static bool valid(Uint8List p) =>
      p.length > header && String.fromCharCodes(p.take(4)) == 'BJFW' && p[4] == 1 && ByteData.sublistView(p).getUint32(8, Endian.little) == p.length - header;

  Future<void> send(Uint8List package, void Function(double) onProgress) async {
    if (!valid(package)) throw const OtaError(0x81);
    final body = Uint8List.sublistView(package, header);
    var pos = -1, done = false;
    Object? failed;
    Completer<void>? moved;
    final sub = replies.listen((r) {
      if (r.length < 5) return;
      final at = r[1] | r[2] << 8 | r[3] << 16 | r[4] << 24;
      if (r[0] == 2) {
        done = true;
      } else if (r[0] >= 0x80) {
        failed = OtaError(r[0]);
      } else if (r[0] == 1 && at > pos && at <= body.length) {
        pos = at;
      } else {
        return; // jawaban ganda
      }
      if (moved?.isCompleted == false) moved!.complete();
    }, onDone: () {
      failed ??= const OtaError(0);
      if (moved?.isCompleted == false) moved!.complete();
    });

    /// true bila alat menjawab.
    Future<bool> step(Future<void> Function() send, Duration limit) async {
      final m = moved = Completer<void>();
      await send();
      final ok = await m.future.then((_) => true).timeout(limit, onTimeout: () => false);
      if (failed != null) throw failed!;
      return ok;
    }

    try {
      if (!await step(() => control([1, ...package.take(header)]), wait * 3)) throw const OtaError(0);
      var tries = 0;
      while (!done) {
        final from = pos, to = min(from + block, body.length);
        final ok = await step(() async {
          for (var a = from; a < to && failed == null; a += chunk) {
            final n = min(chunk, to - a);
            final p = Uint8List(n + 4)..setRange(4, n + 4, body, a);
            ByteData.sublistView(p).setUint32(0, a, Endian.little);
            await data(p);
          }
        }, to == body.length ? wait * 4 : wait); // blok terakhir: alat memeriksa seluruh berkas
        if (ok) {
          tries = 0;
          onProgress(done ? 1 : pos / body.length);
        } else if (++tries >= 6) {
          control([2]).ignore();
          throw const OtaError(0);
        }
      }
    } on OtaError {
      rethrow;
    } catch (_) {
      throw const OtaError(0); // Bluetooth putus saat menulis
    } finally {
      await sub.cancel();
    }
  }
}
