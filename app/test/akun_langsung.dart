// Aturan Firestore dan REST Firebase lewat emulator resmi. Bukan bagian dari `flutter test`. Cara menjalankan: server/firebase/README.md
import 'dart:convert';
import 'package:botjah_app/services/account.dart';
import 'package:botjah_app/services/sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'akun_test.dart' show Hp, Awan, isiHp, pindah, isi;
import 'social_test.dart' show MemSeed;
import 'widget_test.dart' show FakeKeys;

const db = 'http://127.0.0.1:8087/v1', auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1', token = 'http://127.0.0.1:9099/securetoken.googleapis.com/v1';
const lokal = FirebaseSetup(apiKey: 'K', project: 'demo-botjah', webClient: 'web', authUrl: auth, tokenUrl: token, dbUrl: db);

class HpAsli extends Hp {
  HpAsli(this.orang) : super(Awan());
  final String orang;
  // Emulator menerima token Google tanpa tanda tangan
  late final _a = Account(setup: lokal, client: http.Client(), store: sesi, google: (_) async => jsonEncode({'sub': 'g-$orang', 'email': '$orang@contoh.id', 'email_verified': true, 'name': 'Nama $orang'}));
  late final _s = Sync(_a, seed: seed, aiKey: FakeKeys(), linkKey: MemSeed());
  @override
  Account get account => _a;
  @override
  Sync get sync => _s..relaunch = (f) => f();
}

void main() {
  test('cadangkan, pindah HP, aturan, hapus akun', () async {
    pindah({});
    final a = HpAsli('ana'), b = HpAsli('ana'), c = HpAsli('budi');
    await isiHp(a);
    expect(await a.masuk(), Found.empty);
    expect((a.sync.failed, a.account.email), (false, 'ana@contoh.id'));
    final awal = await a.sync.download();
    expect(awal.keys, containsAll(['profil', 'kemajuan', 'teman', 'p_latihan']));
    final hpA = await isi();
    pindah({});
    expect(await b.masuk(), Found.restored);
    expect(b.seed.v, a.seed.v);
    expect((await isi())['botjah_name'], 'Miko');
    pindah(hpA);
    expect(await a.sync.push(force: true), isFalse);
    expect(a.account.notice, contains('HP lain'));

    pindah({});
    await c.masuk();
    final root = '$db/${lokal.root}/users', ana = b.account.uid, budi = c.account.uid;
    Future<int> coba(String m, String path, {Object? json, bool login = true}) async => login
        ? (await c.account.send(m, '$root/$path', auth: true, json: json)).statusCode
        : (await http.get(Uri.parse('$root/$path'))).statusCode;
    Map isiDoc(Map f) => {'fields': f};
    expect(await coba('GET', budi), 200);
    expect([await coba('GET', ana), await coba('GET', '$ana/data'), await coba('GET', '$ana/data/teman')], everyElement(403));
    expect((await c.account.send('GET', root, auth: true)).statusCode, 403); // daftar semua pengguna
    expect([await coba('PATCH', '$ana/data/x', json: isiDoc({'d': {'stringValue': 'x'}})), await coba('DELETE', '$ana/data/teman')], everyElement(403));
    expect([await coba('GET', budi, login: false), await coba('GET', '$budi/data', login: false)], everyElement(403));
    expect(await coba('PATCH', '$budi/data/x', json: isiDoc({'d': {'stringValue': 'x'}})), 200);
    expect(await coba('PATCH', '$budi/data/x', json: isiDoc({'d': {'integerValue': '5'}})), 403);
    expect(await coba('PATCH', '$budi/data/x', json: isiDoc({'d': {'stringValue': 'x'}, 'lain': {'stringValue': 'x'}})), 403);
    expect(await coba('PATCH', budi, json: isiDoc({'email': {'stringValue': 'orang@lain.id'}})), 403);

    // Alat di dokumen akun
    final diri = {'email': {'stringValue': 'budi@contoh.id'}, 'alat': {'stringValue': 'A1B2-C3D4-E5F6'}, 'fw': {'stringValue': '4.9'}, 'alat_terakhir': {'integerValue': '5'}};
    expect(await coba('PATCH', budi, json: isiDoc(diri)), 200);
    expect(await coba('PATCH', budi, json: isiDoc({...diri, 'alat': {'stringValue': 'x' * 15}})), 403);
    expect(await coba('PATCH', budi, json: isiDoc({...diri, 'asing': {'stringValue': 'x'}})), 403);
    // Pengelola: tidak bisa mengangkat diri sendiri; sesudah didaftarkan dari Console hanya bisa membaca daftar akun
    final daftar = '$db/${lokal.root}/admin/$budi';
    Future<int> admin(String m, String url, [Object? j]) async => (await c.account.send(m, url, auth: true, json: j)).statusCode;
    expect([await admin('PATCH', daftar, isiDoc({})), await admin('GET', '$db/${lokal.root}/admin')], everyElement(403));
    expect((await http.patch(Uri.parse(daftar), headers: {'Authorization': 'Bearer owner', 'Content-Type': 'application/json'}, body: '{"fields":{}}')).statusCode, 200);
    final semua = await c.account.send('GET', root, auth: true);
    expect((semua.statusCode, (Account.body(semua)['documents'] as List).length), (200, 2));
    expect([await coba('GET', '$ana/data'), await coba('GET', '$ana/data/teman'), await coba('DELETE', ana), await coba('PATCH', ana, json: isiDoc(diri)), await admin('DELETE', daftar)], everyElement(403));

    expect(await b.sync.deleteAccount(() async {}), isTrue);
    await b.account.signIn();
    expect(b.account.uid, isNot(ana)); // akunnya benar-benar baru
    expect(await b.sync.download(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
