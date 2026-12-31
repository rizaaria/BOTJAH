import 'dart:convert';
import 'dart:typed_data';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/progress.dart';
import 'package:botjah_app/services/relay.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Hub {
  final relays = <FakeRelay>[];
  final log = <(String, Uint8List)>[];
  void send(String t, Uint8List d) {
    log.add((t, d));
    for (final r in [...relays]) {
      if (r.online && r.topics.contains(t)) r.onMessage?.call(t, d);
    }
  }
}

class FakeRelay extends Relay {
  FakeRelay(this.hub) {
    hub.relays.add(this);
  }
  final Hub hub;
  final topics = <String>{};
  bool _on = false;
  @override
  bool get online => _on;
  @override
  void connect() => set(true);
  void set(bool v) {
    if (_on == v) return;
    _on = v;
    onState?.call(v);
  }

  @override
  void subscribe(String t) => topics.add(t);
  @override
  void unsubscribe(String t) => topics.remove(t);
  @override
  bool publish(String t, List<int> d) {
    if (_on) hub.send(t, Uint8List.fromList(d));
    return _on;
  }

  @override
  void close() => _on = false;
}

class MemSeed implements SeedStore {
  String? v;
  @override
  Future<String?> read() async => v;
  @override
  Future<void> write(String? x) async => v = x;
}

class Orang {
  Orang(this.hub);
  final Hub hub;
  final seed = MemSeed();
  late FakeRelay relay;
  late Social s;
  final events = <String>[];
  Future<void> open([String? name]) async {
    final d = BotjahDevice();
    s = Social(device: d, progress: Progress(), seed: seed, relay: (_) => relay = FakeRelay(hub))..onEvent = (e) => events.add(e.kind);
    await s.progress.load();
    name == null ? await s.load() : await s.enable(name);
  }
}

Future<void> wait([int ms = 250]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Hub hub;
  late Orang a, b;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    hub = Hub();
    a = Orang(hub);
    b = Orang(hub);
    await a.open('Ana');
    await b.open('Budi');
  });
  tearDown(() {
    a.s.dispose();
    b.s.dispose();
  });

  Future<(Friend, Friend)> berteman() async {
    final i = await a.s.createInvite();
    await b.s.join(' ${Social.pretty(i.code).toLowerCase()} ');
    await wait();
    await a.s.accept(a.s.requests.single);
    await wait();
    return (a.s.friends.single, b.s.friends.single);
  }

  test('tambah teman lewat kode, harus diterima dulu', () async {
    final i = await a.s.createInvite();
    await b.s.join(i.code);
    await wait();
    expect((a.s.requests.single.name, a.s.friends.length, b.s.friends.length, b.s.joining.length), ('Budi', 0, 0, 1));
    expect(a.events, ['req']);
    await a.s.accept(a.s.requests.single);
    await wait();
    expect((a.s.friends.single.name, b.s.friends.single.name, b.s.joining.length), ('Budi', 'Ana', 0));
    expect(b.events, ['acc']);
    expect(a.s.friends.single.online && b.s.friends.single.online, isTrue);
    expect(a.s.progress.total(Act.addFriend) + b.s.progress.total(Act.addFriend), 2);
  });

  test('kode salah, kode sendiri, dan tolak', () async {
    final i = await a.s.createInvite();
    await expectLater(a.s.join(i.code), throwsA(isA<SocialException>()));
    await expectLater(b.s.join('abc'), throwsA(isA<SocialException>()));
    await b.s.join('AAAABBBB');
    await b.s.join(i.code);
    await wait();
    a.s.reject(a.s.requests.single);
    await wait();
    expect((a.s.friends.length, a.s.requests.length, b.s.friends.length), (0, 0, 0));
  });

  test('pelukan, pesan, suara sampai dan terkonfirmasi; isinya terenkripsi', () async {
    final (fb, fa) = await berteman();
    hub.log.clear();
    a.s.sendAction(fb, 'hug');
    a.s.sendText(fb, 'rahasia kita');
    a.s.sendVoice(fb, VoiceClip.meow());
    await wait();
    expect(b.s.messages(fa).map((m) => m.kind), ['hug', 'text', 'voice']);
    expect(b.s.messages(fa)[2].voice!.pcm, VoiceClip.meow().pcm);
    expect(fa.unread, 3);
    expect(a.s.messages(fb).every((m) => m.delivered), isTrue);
    for (final (t, d) in hub.log) {
      expect('$t${latin1.decode(d)}', isNot(anyOf(contains('rahasia'), contains('Ana'), contains('hug'))));
    }
    expect((fa.bond, fb.bond), (18, 18));
  });

  test('kiriman saat teman luring menyusul, sekali saja, walau aplikasi dibuka ulang', () async {
    final (fb, _) = await berteman();
    b.relay.set(false);
    a.s.sendText(fb, 'halo?');
    await wait();
    expect(a.s.messages(fb).single.delivered, isFalse);
    await b.s.saveNow();
    final data = (await SharedPreferences.getInstance()).getString('social')!;
    expect(data, contains('Ana'));
    b.relay.set(true);
    await wait();
    b.relay.set(false);
    b.relay.set(true);
    await wait();
    expect(b.s.messages(b.s.friends.single).map((m) => m.text), ['halo?']);
    expect(a.s.messages(fb).single.delivered, isTrue);
    // Buka ulang Budi dari penyimpanan
    await b.s.saveNow();
    b.s.dispose();
    hub.relays.remove(b.relay);
    await b.open();
    expect((b.s.friends.single.name, b.s.messages(b.s.friends.single).single.text), ('Ana', 'halo?'));
    a.s.sendText(fb, 'lagi');
    await wait();
    expect(b.s.messages(b.s.friends.single).last.text, 'lagi');
  });

  test('pasangan: minta, terima, tanya jawab, akhiri', () async {
    final (fb, fa) = await berteman();
    a.s.askCouple(fb);
    await wait();
    expect((fb.couple, fa.couple, b.events.last), (CoupleState.asking, CoupleState.asked, 'cq'));
    b.s.acceptCouple(fa);
    await wait();
    expect((a.s.partner, b.s.partner), (fb, fa));
    expect(fb.coupleSince, isNotNull);
    expect(() => a.s.askCouple(fb), throwsA(isA<SocialException>()));
    a.s.answer(fb, 'kamu');
    await wait();
    expect(fa.answers[b.s.questionDay], (null, 'kamu'));
    b.s.answer(fa, 'kita');
    await wait();
    expect(fb.answers[a.s.questionDay], ('kamu', 'kita'));
    expect((fa.love, fb.love), (30, 30));
    b.s.endCouple(fa);
    await wait();
    expect((a.s.partner, b.s.partner, a.events.last), (null, null, 'cx'));
  });

  test('saling meminta bersamaan tetap jadi pasangan', () async {
    final (fb, fa) = await berteman();
    a.s.askCouple(fb);
    b.s.askCouple(fa);
    await wait();
    expect((a.s.partner, b.s.partner), (fb, fa));
  });

  test('orang asing, data rusak, dan kiriman ulang diabaikan', () async {
    final (fb, fa) = await berteman();
    a.s.sendText(fb, 'satu');
    await wait();
    final asli = hub.log.where((e) => e.$1.endsWith(b.s.myId)).toList();
    for (final (t, d) in asli) {
      hub.send(t, d);
      hub.send(t, Uint8List.fromList([...d]..[d.length - 1] ^= 1));
      hub.send(t, d.sublist(0, 20));
    }
    hub.send('botjah1/k/${b.s.myId}', Uint8List(0));
    hub.send('botjah1/k/${b.s.myId}', Uint8List.fromList(List.filled(100, 3)));
    final c = Orang(hub);
    await c.open('Cici');
    // Cici tahu alamat Budi tapi bukan temannya
    c.s.addPractice();
    await wait();
    expect((b.s.messages(fa).length, b.s.friends.length, b.s.requests.length), (1, 1, 0));
    b.s.remove(fa);
    await wait();
    expect((a.s.friends.length, b.s.friends.length), (0, 0));
    c.s.dispose();
  });

  test('teman latihan membalas dan bisa jadi pasangan', () async {
    a.s.addPractice();
    final p = a.s.friends.single;
    a.s.sendAction(p, 'hug');
    a.s.askCouple(p);
    await wait(1800);
    expect(a.s.messages(p).map((m) => (m.kind, m.me)), [('hug', true), ('hug', false)]);
    expect(a.s.partner, p);
    expect(hub.log, isEmpty);
  });

  test('kode masih berlaku setelah aplikasi dibuka ulang', () async {
    final i = await a.s.createInvite();
    await a.s.saveNow();
    a.s.dispose();
    hub.relays.remove(a.relay);
    await a.open();
    await b.s.join(i.code);
    await wait();
    expect((a.s.myInvite!.code, a.s.requests.single.name), (i.code, 'Budi'));
  });

  test('teks dibersihkan', () {
    expect(Social.clean('  a\u202eb\u0000c\n ', 10), 'abc');
    expect(Social.clean('🐱🐱🐱', 2), '🐱🐱');
    expect(Social.clean(5, 9), '');
  });
}
