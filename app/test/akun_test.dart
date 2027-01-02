import 'dart:convert';
import 'dart:ui' show Size;
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/account.dart';
import 'package:botjah_app/services/ai_chat.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/progress.dart';
import 'package:botjah_app/services/pusher.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/sync.dart';
import 'package:flutter/material.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'social_test.dart' show MemSeed, Hub, Orang, wait;
import 'widget_test.dart' show FakeKeys, openWith, reveal, settle, close;

const setup = FirebaseSetup(apiKey: 'K', project: 'uji', webClient: 'web');

/// Firebase tiruan: login, token, dan Firestore di memori.
class Awan {
  final docs = <String, Map<String, dynamic>>{};
  final log = <String>[];
  bool mati = false, kedaluwarsa = false;
  int tulis = 0, hapusAkun = 0;
  late final client = MockClient((r) async {
    if (mati) throw http.ClientException('luring');
    log.add('${r.method} ${r.url.path}');
    http.Response j(Object o, [int c = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), c);
    final p = r.url.path;
    if (p.endsWith('signInWithIdp')) {
      final g = Uri.splitQueryString((jsonDecode(r.body) as Map)['postBody'] as String)['id_token']!;
      return j({'localId': 'uid-$g', 'email': '$g@x.id', 'displayName': 'Nama $g', 'idToken': 'T-$g', 'refreshToken': 'R-$g', 'expiresIn': '3600'});
    }
    if (p.endsWith('accounts:delete')) {
      hapusAkun++;
      return j({});
    }
    if (p.endsWith('/token')) return kedaluwarsa ? j({'error': {'message': 'TOKEN_EXPIRED'}}, 400) : j({'id_token': 'T-${r.bodyFields['refresh_token']!.substring(2)}', 'refresh_token': r.bodyFields['refresh_token'], 'expires_in': '3600'});
    final uid = 'uid-${r.headers['Authorization']!.substring(9)}';
    if (p.endsWith(':commit')) {
      for (final w in (jsonDecode(r.body) as Map)['writes'] as List) {
        final n = ((w as Map)['delete'] ?? (w['update'] as Map)['name']) as String;
        if (!n.contains('/users/$uid')) return j({'error': {'message': 'PERMISSION_DENIED'}}, 403);
        tulis++;
        final mask = (w['updateMask'] as Map?)?['fieldPaths'] as List? ?? const [];
        w['delete'] != null ? docs.remove(n) : docs[n] = {...?docs[n]?..removeWhere((k, _) => mask.contains(k)), ...(w['update'] as Map)['fields'] as Map};
      }
      return j({});
    }
    final n = p.substring(p.indexOf('projects/'));
    if (n.endsWith('/data')) return j({'documents': [for (final e in docs.entries) if (e.key.startsWith('$n/')) {'name': e.key, 'fields': e.value}]});
    return docs[n] == null ? j({'error': {'message': 'NOT_FOUND'}}, 404) : j({'name': n, 'fields': docs[n]!});
  });
}

/// Satu HP: penyimpanan sendiri, akun, dan sinkronisasi.
class Hp {
  Hp(this.awan, {this.google = 'ana'}) {
    sync.relaunch = (f) async {
      muatUlang++;
      await f();
    };
  }
  final Awan awan;
  String? google;
  int muatUlang = 0;
  final seed = MemSeed(), sesi = MemSeed(), ai = FakeKeys('gsk_x'), alat = MemSeed();
  late final account = Account(setup: setup, client: awan.client, store: sesi, google: (_) async => google);
  late final sync = Sync(account, seed: seed, aiKey: ai, linkKey: alat);

  Future<Found?> masuk({bool? pilih}) async {
    if (!await account.signIn()) return null;
    final f = await sync.meet();
    if (f == Found.ask) await sync.settle(keep: pilih!);
    if (f == Found.restored) await sync.settle(keep: false);
    if (f == Found.empty) await sync.settle(keep: true);
    await account.finish();
    await sync.push(force: true);
    return f;
  }
}

Future<Map<String, Object>> isi() async {
  final p = await SharedPreferences.getInstance();
  return {for (final k in p.getKeys()) k: p.get(k)!};
}

/// Ganti HP: isi penyimpanan lain.
void pindah(Map<String, Object> v) => SharedPreferences.setMockInitialValues(v);

Future<void> isiHp(Hp h) async {
  final d = BotjahDevice(), p = Progress();
  await d.load();
  await d.setName('Miko');
  await d.setDeviceMac('AA:BB:CC:DD:EE:FF');
  await d.setLook(ears: 'kelinci');
  await p.load();
  p.record(Act.water);
  final ai = AiService(keys: FakeKeys());
  await ai.add(ai.chat, const AiMsg('halo', me: true));
  await ai.add(ai.chat, const AiMsg('hai juga "kamu" 😺'));
  final s = Social(device: d, progress: p, seed: h.seed, relay: (_) => Hub().relay());
  await s.enable('Ana');
  s.addPractice();
  s.sendText(s.friends.single, 'rahasia kecil');
  await s.saveNow();
  await wait(50);
  s.dispose();
}

void main() {
  setUp(() => pindah({}));

  test('HP pertama mencadangkan, HP kedua mendapat semuanya, HP pertama dilepas', () async {
    final awan = Awan(), a = Hp(awan), b = Hp(awan);
    await isiHp(a);
    expect(await a.masuk(), Found.empty);
    expect((a.account.ready, a.sync.failed, a.sync.last != null), (true, false, true));
    final ids = awan.docs.keys.map((k) => k.split('/').last).toList();
    expect(ids, containsAll(['uid-ana', 'profil', 'kemajuan', 'teman', 'p_latihan']));
    expect(ids.where((k) => k.startsWith('c_')).length, 1);
    final teks = jsonEncode(awan.docs);
    expect(teks, isNot(contains('AA:BB'))); // alat asli dan kunci AI tidak ikut
    expect(teks, isNot(contains('gsk_')));
    final hpA = await isi(), seedA = a.seed.v;

    pindah({});
    expect(await b.masuk(), Found.restored);
    final d = BotjahDevice(), ai = AiService(keys: FakeKeys()), p = Progress();
    await d.load();
    await ai.load();
    await p.load();
    expect((d.name, d.ears, d.deviceMac, p.count(Act.water)), ('Miko', 'kelinci', '', 1));
    expect([for (final m in ai.chats.single.msgs) m.text], ['halo', 'hai juga "kamu" 😺']);
    expect(b.seed.v, seedA);
    final s = Social(device: d, progress: p, seed: b.seed, relay: (_) => Hub().relay());
    await s.load();
    expect((s.nickname, s.messages(s.friends.single).first.text), ('Ana', 'rahasia kecil'));
    s.dispose();

    // HP pertama dibuka lagi: akunnya sudah pindah, jadi isinya dilepas dan tidak menimpa
    pindah(hpA);
    final n = awan.tulis;
    expect(await a.sync.push(force: true), isFalse);
    expect((awan.tulis, a.muatUlang, a.account.ready, a.seed.v, a.ai.v), (n, 1, false, null, null));
    expect(a.account.notice, contains('HP lain'));
    expect((await isi()).keys.where((k) => !k.startsWith('bahasa')), isEmpty);
    // Masuk lagi: kembali ke HP pertama
    expect(await a.masuk(), Found.restored);
    expect(a.seed.v, seedA);
  });

  test('hanya yang berubah yang ditulis, yang dihapus ikut terhapus', () async {
    final awan = Awan(), a = Hp(awan);
    await isiHp(a);
    await a.masuk();
    var n = awan.tulis;
    final l = awan.log.length;
    expect(await a.sync.push(), isTrue);
    expect((awan.tulis - n, awan.log.length - l), (0, 0)); // tidak ada perubahan: tidak ada permintaan
    final p = await SharedPreferences.getInstance(), ai = AiService(keys: FakeKeys());
    // Status daring teman berubah terus: tidak dihitung
    final j = jsonDecode(p.getString('social')!) as Map;
    ((j['f'] as List).first as Map)['s'] = 123456;
    await p.setString('social', jsonEncode(j));
    await a.sync.push();
    expect(awan.tulis, n);
    await ai.load();
    await ai.add(ai.chat, const AiMsg('obrolan kedua', me: true));
    await a.sync.push();
    expect(awan.tulis - n, 2); // akun dan satu obrolan
    n = awan.tulis;
    await ai.deleteAll();
    await a.sync.push();
    expect((awan.tulis - n, awan.docs.keys.where((k) => k.contains('/c_')).length), (3, 0));
  });

  test('kode dan firmware alat asli tercatat di akun, lalu terhapus saat alat dilepas', () async {
    pindah({'device_info': ['1', '161', '178', '195', '212', '229', '246', '4', '9']});
    final awan = Awan(), h = Hp(awan);
    Map dok() => awan.docs.entries.singleWhere((e) => e.key.endsWith('/users/uid-ana')).value;
    await h.masuk();
    expect((dok()['alat'] as Map)['stringValue'], 'A1B2-C3D4-E5F6');
    expect((dok()['fw'] as Map)['stringValue'], '4.9');
    expect((dok()['alat_terakhir'] as Map)['integerValue'], '0'); // belum pernah tersambung sejak versi ini
    var sambung = true;
    h.sync.deviceLive = () => sambung;
    await h.sync.push(force: true);
    final kapan = (dok()['alat_terakhir'] as Map)['integerValue'] as String;
    expect(DateTime.now().millisecondsSinceEpoch - int.parse(kapan), lessThan(5000));
    sambung = false;
    await h.sync.push(force: true);
    expect((dok()['alat_terakhir'] as Map)['integerValue'], kapan);
    await (await SharedPreferences.getInstance()).remove('device_info');
    await h.sync.push(force: true);
    expect(dok().keys, isNot(anyOf(contains('alat'), contains('fw'), contains('alat_terakhir'))));
    expect((dok()['email'] as Map)['stringValue'], 'ana@x.id');
  });

  test('kedua sisi berisi: pengguna memilih', () async {
    for (final pilih in [true, false]) {
      final awan = Awan(), a = Hp(awan), b = Hp(awan);
      pindah({});
      await isiHp(a);
      await a.masuk();
      pindah({'device_mac': 'DEMO', 'botjah_name': 'Lokal', 'xp': 900});
      await b.account.signIn();
      expect(await b.sync.meet(), Found.ask);
      expect(b.sync.cloudSummary, (1, 1, 1));
      await b.sync.settle(keep: pilih);
      await b.account.finish();
      await b.sync.push(force: true);
      final p = await SharedPreferences.getInstance();
      expect((p.getString('botjah_name'), awan.docs.keys.where((k) => k.contains('/c_')).length), pilih ? ('Lokal', 0) : ('Miko', 1));
      expect(b.seed.v != null, !pilih);
    }
  });

  test('batal, luring, sesi habis, akun lain, dan hapus akun', () async {
    final awan = Awan(), a = Hp(awan);
    await isiHp(a);
    a.google = null;
    expect(await a.masuk(), isNull);
    a.google = 'ana';
    awan.mati = true;
    await expectLater(a.masuk(), throwsA(isA<AccountException>()));
    expect(a.account.ready, isFalse);
    awan.mati = false;
    await a.masuk();
    awan.mati = true;
    expect(await a.sync.push(force: true), isFalse);
    expect((a.sync.failed, a.account.ready), (true, true)); // tetap bisa dipakai tanpa internet
    awan.mati = false;

    // Aplikasi dibuka lagi: sesi terbaca, token diperbarui
    final lagi = Account(setup: setup, client: awan.client, store: a.sesi);
    await lagi.load();
    expect((lagi.ready, lagi.email, await lagi.idToken()), (true, 'ana@x.id', 'T-ana'));
    awan.kedaluwarsa = true;
    final habis = Account(setup: setup, client: awan.client, store: a.sesi);
    await habis.load();
    await expectLater(habis.idToken(), throwsA(isA<AccountException>().having((e) => e.expired, 'expired', true)));
    expect((habis.ready, habis.notice.isNotEmpty), (false, true));
    awan.kedaluwarsa = false;
    expect(await a.masuk(), Found.same); // data HP tetap

    // Orang lain masuk di HP ini: isi milik Ana tidak ikut ke akunnya
    a.google = 'budi';
    expect(await a.masuk(), Found.restored);
    expect(jsonEncode([for (final e in awan.docs.entries) if (e.key.contains('uid-budi')) e.value]), isNot(contains('Miko')));
    expect(a.seed.v, isNull);

    a.google = 'ana';
    await expectLater(a.sync.deleteAccount(() async {}), throwsA(isA<AccountException>())); // akun Google yang salah
    a.google = 'budi';
    var pamit = 0;
    expect(await a.sync.deleteAccount(() async => pamit++), isTrue);
    expect((pamit, awan.hapusAkun, awan.docs.keys.where((k) => k.contains('uid-budi')).length, a.account.ready), (1, 1, 0, false));
    expect(awan.docs.keys.where((k) => k.contains('uid-ana')), isNotEmpty);
  });

  test('HP teman dibangunkan bila belum ada tanda terima, isinya tetap terkunci', () async {
    final hub = Hub(), a = Orang(hub), b = Orang(hub);
    await a.open('Ana');
    await b.open('Budi');
    a.s.pushAfter = const Duration(milliseconds: 30);
    final kirim = <(String, String)>[];
    var hidup = true;
    a.s.pusher = (t, d) async {
      kirim.add((t, d));
      return hidup;
    };
    b.s.pushAddress = 'token-budi:1';
    final i = await a.s.createInvite();
    await b.s.join(i.code);
    await wait();
    await a.s.accept(a.s.requests.single);
    await wait();
    final f = a.s.friends.single;
    expect(f.push, 'token-budi:1');
    kirim.clear();
    a.s.sendText(f, 'sudah terbuka');
    await wait();
    expect(kirim, isEmpty); // langsung diterima: tidak perlu dibangunkan
    b.relay.set(false);
    a.s.sendText(f, 'bangun dong');
    await wait();
    expect((kirim.length, kirim.single.$1), (1, 'token-budi:1'));
    expect(latin1.decode(base64.decode(kirim.single.$2)), isNot(contains('bangun')));
    b.events.clear();
    await b.s.receive(kirim.single.$2);
    await b.s.receive(kirim.single.$2); // datang dua kali
    await b.s.receive('AAAA');
    await b.s.receive('bukan base64!');
    await wait();
    expect(b.events, ['text']);
    expect(b.s.messages(b.s.friends.single).last.text, 'bangun dong');
    b.relay.set(true); // tanda terima menyusul
    await wait();
    expect(a.s.messages(f).last.delivered, isTrue);
    b.relay.set(false);
    hidup = false; // aplikasinya sudah dihapus
    a.s.sendText(f, 'x');
    await wait();
    expect(f.push, '');
    a.s.dispose();
    b.s.dispose();
  });

  test('perantara dorong: status jawaban', () async {
    var kode = 200, n = 0;
    final c = MockClient((r) async {
      if (!r.url.path.endsWith('/kirim')) return http.Response(jsonEncode({'localId': 'uid-ana', 'idToken': 'T-ana', 'refreshToken': 'R', 'expiresIn': '3600'}), 200);
      n++;
      expect(r.headers['Authorization'], 'Bearer T-ana');
      expect(jsonDecode(r.body), {'ke': 'abc', 'd': 'AQ=='});
      return http.Response('{}', kode);
    });
    final a = Account(setup: setup, client: c, store: MemSeed(), google: (_) async => 'ana');
    Pusher baru() => Pusher(a, () => 'https://p.id');
    expect((await baru()('abc', 'AQ=='), n), (true, 0)); // belum masuk
    await a.signIn();
    await a.finish();
    expect(await baru()('abc', 'AQ=='), isTrue);
    kode = 410;
    expect(await baru()('abc', 'AQ=='), isFalse);
    kode = 502;
    await expectLater(baru()('abc', 'AQ=='), throwsA(anything));
    kode = 503;
    final p = baru();
    n = 0;
    expect((await p('abc', 'AQ=='), await p('abc', 'AQ=='), n), (true, true, 1));
  });

  testWidgets('halaman masuk menutup aplikasi sampai login, lalu akun ada di Pengaturan', (t) async {
    final awan = Awan(), h = Hp(awan);
    await openWith(t, h.account, h.sync, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko'});
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
    h.google = null;
    await t.tap(find.byKey(const ValueKey('masuk')));
    await settle(t);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    awan.mati = true;
    h.google = 'ana';
    await t.tap(find.byKey(const ValueKey('masuk')));
    await settle(t);
    expect(find.textContaining('Periksa internet'), findsOneWidget);
    awan.mati = false;
    await t.tap(find.byKey(const ValueKey('masuk')));
    await settle(t);
    expect(find.text('Beranda'), findsOneWidget);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('ana@x.id'));
    await t.tap(find.text('ana@x.id'));
    await settle(t);
    expect(find.textContaining('Tercadangkan hari ini'), findsOneWidget);
    await reveal(t, find.text('Keluar'));
    await t.tap(find.text('Keluar'));
    await settle(t);
    await t.tap(find.text('Keluar').last);
    await settle(t);
    expect((h.account.ready, h.muatUlang), (false, 1));
    await close(t);
  });

  testWidgets('layar kecil dan huruf besar muat', (t) async {
    final h = Hp(Awan());
    await openWith(t, h.account, h.sync, size: const Size(320, 568), scale: 1.4);
    await settle(t);
    expect(t.takeException(), isNull);
    await close(t);
  });
}
