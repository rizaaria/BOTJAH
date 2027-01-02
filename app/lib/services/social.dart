import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/aksesori.dart';
import '../models/botjah_device.dart';
import 'progress.dart';
import 'permainan.dart';
import 'questions.dart';
import 'relay.dart';
import 'voice_clip.dart';
import '../lang.dart';

/// Tempat kunci identitas. Android: terenkripsi. Browser: penyimpanan situs ini.
abstract class SeedStore {
  Future<String?> read();
  Future<void> write(String? v);
}

class DeviceSeedStore implements SeedStore {
  static const _name = 'social_seed';
  final _s = const FlutterSecureStorage();
  @override
  Future<String?> read() async => kIsWeb ? (await SharedPreferences.getInstance()).getString(_name) : await _s.read(key: _name);
  @override
  Future<void> write(String? v) async {
    if (kIsWeb) {
      final p = await SharedPreferences.getInstance();
      v == null ? await p.remove(_name) : await p.setString(_name, v);
    } else {
      v == null ? await _s.delete(key: _name) : await _s.write(key: _name, value: v);
    }
  }
}

class SocialException implements Exception {
  final String message;
  const SocialException(this.message);
  @override
  String toString() => message;
}

enum FriendState { incoming, active }

enum CoupleState { none, asked, asking, active }

class SocialMsg {
  final String id, kind; // kind: text, voice, hug, pinch, miss, sip, suit, draw
  String text; // suit dan draw: keadaan permainannya (permainan.dart)
  final bool me;
  final DateTime at;
  bool delivered;
  final VoiceClip? voice; // hanya di memori
  SocialMsg({required this.id, required this.kind, this.text = '', required this.me, required this.at, this.delivered = false, this.voice});

  Map<String, Object> toJson() => {'i': id, 'k': kind, 'x': text, 'm': me, 'a': at.millisecondsSinceEpoch, 'd': delivered};
  factory SocialMsg.fromJson(Map j) => SocialMsg(
      id: j['i'] as String, kind: j['k'] as String, text: j['x'] as String, me: j['m'] as bool, at: DateTime.fromMillisecondsSinceEpoch(j['a'] as int), delivered: j['d'] as bool);
}

class Friend {
  final String id; // sidik jari kunci publik
  final Uint8List pub;
  String name, color, ears, tail, hat, outfit;
  int level, mood, bond, love;
  int won, lost; // skor suit
  bool plays; // aplikasinya sudah mengenal permainan
  DateTime? lastSeen;
  FriendState state;
  CoupleState couple;
  DateTime? coupleSince;
  final bool bot;
  int unread;
  Map<String, int> bondDay; // batas XP harian per jenis
  String bondDate;
  Map<int, (String?, String?)> answers; // hari -> (saya, dia)
  Map<int, String> asked; // hari -> pertanyaannya, supaya riwayat tetap benar bila daftarnya bertambah
  int glasses; // minum pasangan, berlaku untuk tanggal glassesDay
  String glassesDay;
  String? proof; // bukti kode undangan, dipakai saat menerima permintaan
  String push; // alamat notifikasi HP-nya, kosong bila mati

  Friend({
    required this.id,
    required this.pub,
    required this.name,
    this.color = 'krem',
    this.ears = 'klasik',
    this.tail = 'kucing',
    this.hat = '',
    this.outfit = '',
    this.won = 0,
    this.lost = 0,
    this.plays = false,
    this.level = 1,
    this.mood = 0,
    this.bond = 0,
    this.love = 0,
    this.lastSeen,
    this.state = FriendState.active,
    this.couple = CoupleState.none,
    this.coupleSince,
    this.bot = false,
    this.unread = 0,
    Map<String, int>? bondDay,
    this.bondDate = '',
    Map<int, (String?, String?)>? answers,
    Map<int, String>? asked,
    this.glasses = 0,
    this.glassesDay = '',
    this.proof,
    this.push = '',
  })  : bondDay = bondDay ?? {},
        answers = answers ?? {},
        asked = asked ?? {};

  static const bondLevels = [0, 100, 300, 700, 1500];
  static List<String> get bondNames => [tr('Kenalan', 'Acquaintance'), tr('Teman', 'Friend'), tr('Dekat', 'Close'), tr('Sahabat', 'Good friend'), tr('Bestie', 'Bestie')];
  static const loveLevels = [0, 150, 450, 1000, 2000];
  static List<String> get loveNames => [tr('Baru jadian', 'Newly together'), tr('Kasmaran', 'Smitten'), tr('Mesra', 'Sweethearts'), tr('Belahan jiwa', 'Soulmates'), tr('Selamanya', 'Forever')];

  static (int, double) _lv(int v, List<int> t) {
    var l = 1;
    while (l < t.length && v >= t[l]) {
      l++;
    }
    return (l, l >= t.length ? 1.0 : (v - t[l - 1]) / (t[l] - t[l - 1]));
  }

  (int, double) get bondLevel => _lv(bond, bondLevels);
  (int, double) get loveLevel => _lv(love, loveLevels);
  bool get online => bot || (lastSeen != null && DateTime.now().difference(lastSeen!).inMinutes < 4);

  Map<String, Object?> toJson() => {
        'id': id, 'pub': base64Url.encode(pub), 'n': name, 'c': color, 'e': ears, 'w': tail, 'l': level, 'm': mood, 'b': bond, 'v': love,
        's': lastSeen?.millisecondsSinceEpoch, 'st': state.index, 'cp': couple.index, 'cs': coupleSince?.millisecondsSinceEpoch, 'bot': bot, 'u': unread,
        'ht': hat, 'of': outfit, 'wn': won, 'ls': lost, 'pl': plays, 'bd': bondDay, 'bt': bondDate, 'p': proof, 'q': {for (final e in answers.entries) '${e.key}': [e.value.$1, e.value.$2]},
        'qt': {for (final e in asked.entries) '${e.key}': e.value}, 'g': glasses, 'gd': glassesDay, 'pt': push,
      };
  factory Friend.fromJson(Map j) {
    DateTime? t(Object? v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);
    return Friend(
      id: j['id'] as String, pub: base64Url.decode(j['pub'] as String), name: j['n'] as String, color: j['c'] as String, ears: j['e'] as String, tail: j['w'] as String,
      level: j['l'] as int, mood: j['m'] as int, bond: j['b'] as int, love: j['v'] as int, lastSeen: t(j['s']), state: FriendState.values[j['st'] as int],
      couple: CoupleState.values[j['cp'] as int], coupleSince: t(j['cs']), bot: j['bot'] == true, unread: j['u'] as int, bondDay: Map<String, int>.from(j['bd'] as Map), bondDate: j['bt'] as String,
      hat: Aksesori.isHat(j['ht']) ? j['ht'] as String : '', outfit: Aksesori.isOutfit(j['of']) ? j['of'] as String : '', won: j['wn'] as int? ?? 0, lost: j['ls'] as int? ?? 0, plays: j['pl'] == true,
      proof: j['p'] as String?, answers: {for (final e in (j['q'] as Map).entries) int.parse(e.key as String): ((e.value as List)[0] as String?, (e.value as List)[1] as String?)},
      asked: {for (final e in (j['qt'] as Map? ?? const {}).entries) int.parse(e.key as String): e.value as String}, glasses: j['g'] as int? ?? 0, glassesDay: j['gd'] as String? ?? '', push: j['pt'] as String? ?? '',
    );
  }
}

class _Out {
  final String to, id;
  final Map<String, Object?> body;
  final DateTime at;
  _Out(this.to, this.id, this.body, this.at);
}

class Invite {
  final String code, topic;
  final SecretKey key;
  final DateTime until;
  final String nonce; // hanya untuk undangan yang saya masukkan
  Invite(this.code, this.topic, this.key, this.until, [this.nonce = '']);
  bool get valid => DateTime.now().isBefore(until);
}

/// Yang perlu ditampilkan: di layar aplikasi dan di BOTJAH.
class SocialEvent {
  final Friend friend;
  final String kind, text;
  const SocialEvent(this.friend, this.kind, this.text);
}

/// Teman dan pasangan antar-HP tanpa server sendiri. Semua isi dienkripsi dari HP ke HP
/// (X25519 + AES-GCM); perantara hanya melihat byte acak dan waktu kirimnya.
class Social extends ChangeNotifier {
  Social({required this.device, required this.progress, SeedStore? seed, Relay Function(String clientId)? relay})
      : _seed = seed ?? DeviceSeedStore(),
        _makeRelay = relay ?? ((id) => MqttRelay(url: Uri.parse(brokerUrl), clientId: id)) {
    _look = _lookNow;
    device.addListener(_deviceChanged);
    progress.addListener(_progressChanged);
  }

  /// Broker umum untuk uji coba. Ganti dengan server sendiri sebelum produk dijual.
  static const brokerUrl = 'wss://broker.emqx.io:8084/mqtt';
  static const _root = 'botjah1';
  static const maxText = 300, maxFriends = 50;
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // tanpa I, L, O, 0, 1

  final BotjahDevice device;
  final Progress progress;
  final SeedStore _seed;
  final Relay Function(String) _makeRelay;
  final _x = X25519();
  final _aes = AesGcm.with256bits();
  final _rng = Random.secure();

  Relay? _relay;
  SimpleKeyPair? _pair;
  Uint8List? _pub;
  String myId = '';
  String nickname = '';
  bool get enabled => _pair != null;
  bool get online => _relay?.online ?? false;

  final List<Friend> _friends = [];
  List<Friend> get friends => [..._friends.where((f) => f.state == FriendState.active)]
    ..sort((a, b) => (b.couple == CoupleState.active ? 1 : 0) - (a.couple == CoupleState.active ? 1 : 0) != 0
        ? (b.couple == CoupleState.active ? 1 : 0) - (a.couple == CoupleState.active ? 1 : 0)
        : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  List<Friend> get requests => _friends.where((f) => f.state == FriendState.incoming).toList();
  Friend? get partner => _friends.where((f) => f.couple == CoupleState.active).firstOrNull;
  int get unread => requests.length + _friends.fold(0, (s, f) => s + f.unread + (f.couple == CoupleState.asked ? 1 : 0));

  final Map<String, List<SocialMsg>> _msgs = {};
  List<SocialMsg> messages(Friend f) => List.unmodifiable(_msgs[f.id] ?? const []);

  /// Teman yang saya hapus: id -> (kunci publik, kapan). Bila dia sedang luring saat dihapus,
  /// kabarnya dikirim lagi begitu dia muncul, supaya saya juga hilang dari daftarnya.
  final Map<String, (Uint8List, DateTime)> _gone = {};
  static const _goneDays = 90, _maxGone = 100;

  final List<_Out> _outbox = [];
  final List<String> _seen = [];
  final List<(String, String)> _late = []; // tanda terima yang menunggu sambungan
  final Map<String, SecretKey> _keys = {};
  Invite? myInvite;
  final List<Invite> joining = []; // menunggu diterima
  Timer? _beat;
  bool _foreground = true, _disposed = false;

  /// Suara berikutnya dari BOTJAH dikirim ke teman ini.
  String? walkieTo;
  Friend? get walkieFriend => _friends.where((f) => f.id == walkieTo && f.state == FriendState.active).firstOrNull;

  /// Percakapan yang sedang terbuka: tidak dihitung belum dibaca.
  String? openChat;
  void Function(SocialEvent)? onEvent;

  /// Alamat notifikasi HP ini, ikut di kartu untuk teman. null: belum diketahui.
  String? _push;
  set pushAddress(String? v) {
    if (v == _push) return;
    _push = v;
    if (v != null && enabled) hello();
  }

  /// Membangunkan HP teman lewat FCM. [data] kiriman yang sudah terenkripsi, kosong bila terlalu besar.
  /// false: alamatnya sudah tidak berlaku.
  Future<bool> Function(String address, String data)? pusher;
  Duration pushAfter = const Duration(milliseconds: 2500);

  /// Kiriman yang dibawa notifikasi. Isinya sama persis dengan yang lewat perantara, jadi yang datang dua kali diabaikan.
  Future<void> receive(String data) async {
    if (!enabled) return;
    if (data.isNotEmpty) {
      try {
        final d = base64.decode(data);
        _queue = _queue.then((_) => _onData(_inbox(myId), d)).catchError((Object e) => debugPrint('[Teman] Kiriman diabaikan'));
        await _queue;
      } on FormatException catch (_) {}
    }
    _relay?.check();
  }

  /// Resmi berpasangan, siapa pun yang mengajak.
  void Function(Friend)? onCouple;

  // ── Mulai / berhenti ────────────────────────────────────────
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    nickname = p.getString('social_name') ?? '';
    String? seed;
    try {
      seed = await _seed.read();
    } catch (_) {}
    if (seed == null) return _changed(save: false);
    try {
      final j = jsonDecode(p.getString('social') ?? '{}') as Map;
      _friends.addAll([for (final f in j['f'] as List? ?? []) Friend.fromJson(f as Map)]);
      for (final e in (j['m'] as Map? ?? {}).entries) {
        _msgs[e.key as String] = [for (final m in e.value as List) SocialMsg.fromJson(m as Map)];
      }
      _outbox.addAll([for (final o in j['o'] as List? ?? []) _Out((o as List)[0] as String, o[1] as String, Map<String, Object?>.from(o[2] as Map), DateTime.fromMillisecondsSinceEpoch(o[3] as int))]);
      _seen.addAll(List<String>.from(j['s'] as List? ?? []));
      for (final e in (j['x'] as Map? ?? {}).entries) {
        final v = e.value as List, at = DateTime.fromMillisecondsSinceEpoch(v[1] as int);
        if (DateTime.now().difference(at).inDays < _goneDays) _gone[e.key as String] = (base64Url.decode(v[0] as String), at);
      }
      Invite inv(List l) => Invite(l[0] as String, l[1] as String, SecretKey(base64.decode(l[2] as String)), DateTime.fromMillisecondsSinceEpoch(l[3] as int), l[4] as String);
      joining.addAll([for (final v in j['j'] as List? ?? []) inv(v as List)].where((i) => i.valid));
      final mine = j['v'] == null ? null : inv(j['v'] as List);
      if (mine?.valid ?? false) myInvite = mine;
    } catch (e) {
      debugPrint('[Teman] Data tidak terbaca');
    }
    await _start(base64.decode(seed));
  }

  Future<void> enable(String name) async {
    nickname = clean(name, 20);
    if (nickname.isEmpty) throw SocialException(tr('Isi nama panggilanmu dulu.', 'Enter your nickname first.'));
    final seed = List<int>.generate(32, (_) => _rng.nextInt(256));
    try {
      await _seed.write(base64.encode(seed));
    } catch (_) {
      throw SocialException(tr('Kunci tidak bisa disimpan di perangkat ini.', 'The key cannot be stored on this device.'));
    }
    (await SharedPreferences.getInstance()).setString('social_name', nickname);
    await _start(seed);
  }

  Future<void> rename(String name) async {
    final n = clean(name, 20);
    if (n.isEmpty) return;
    nickname = n;
    (await SharedPreferences.getInstance()).setString('social_name', n);
    hello();
    _changed(save: false);
  }

  Future<void> _start(List<int> seed) async {
    _pair = await _x.newKeyPairFromSeed(seed);
    _pub = Uint8List.fromList((await _pair!.extractPublicKey()).bytes);
    myId = await _idOf(_pub!);
    if (_disposed) return;
    final r = _relay = _makeRelay('bj${myId.substring(0, 20)}');
    r.onMessage = (t, d) => _queue = _queue.then((_) => _onData(t, d)).catchError((Object e) => debugPrint('[Teman] Kiriman diabaikan'));
    r.onState = (on) {
      if (on) {
        for (final (id, o) in _late) {
          _sendTo(id, {'i': _id(), 'a': DateTime.now().millisecondsSinceEpoch, 't': 'ok', 'o': o}).ignore();
        }
        _late.clear();
        hello(ask: true);
        _flush();
      }
      _changed(save: false);
    };
    r.background = !_foreground;
    r.subscribe(_inbox(myId));
    if (myInvite != null) r.subscribe(myInvite!.topic);
    r.connect();
    _beat = Timer.periodic(const Duration(minutes: 3), (_) {
      if (_foreground) hello();
      if (myInvite?.valid == false) cancelInvite();
      _changed(save: false); // status daring menua
    });
    _changed(save: false);
  }

  Future<void> _queue = Future.value();

  /// Hapus identitas dan semua teman dari perangkat ini.
  Future<void> disable() async {
    for (final f in _friends) {
      _sendNow(f, {'t': 'bye'});
    }
    await _queue;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _beat?.cancel();
    _relay?.close();
    _relay = null;
    _pair = null;
    _friends.clear();
    _msgs.clear();
    _outbox.clear();
    _gone.clear();
    _seen.clear();
    _keys.clear();
    joining.clear();
    myInvite = null;
    walkieTo = null;
    await _seed.write(null);
    _changed();
  }

  void setForeground(bool v) {
    if (_foreground == v) return;
    _foreground = v;
    if (!enabled) return;
    _relay?.background = !v;
    if (v) _relay?.check();
    hello(away: !v, ask: v);
  }

  /// Denyut dari Android saat HP tidur.
  void beat() {
    _relay?.check();
    _flush();
  }

  // ── Undangan ────────────────────────────────────────────────
  static String normalize(String c) => c.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  static String pretty(String c) => '${c.substring(0, 4)}-${c.substring(4)}';

  Future<Invite> _invite(String code, [String nonce = '']) async {
    final k = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 20000, bits: 384)
        .deriveKey(secretKey: SecretKey(utf8.encode(code)), nonce: utf8.encode('botjah-undangan-1'));
    final b = await k.extractBytes();
    return Invite(code, '$_root/u/${_hex(b.sublist(32))}', SecretKey(b.sublist(0, 32)), DateTime.now().add(const Duration(hours: 24)), nonce);
  }

  /// Kode 8 huruf, berlaku 24 jam, bisa dipakai beberapa teman. Setiap permintaan tetap harus diterima.
  Future<Invite> createInvite() async {
    if (myInvite?.valid ?? false) return myInvite!;
    final i = await _invite(List.generate(8, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join());
    myInvite = i;
    _relay?.subscribe(i.topic);
    _changed();
    return i;
  }

  void cancelInvite() {
    if (myInvite != null) _relay?.unsubscribe(myInvite!.topic);
    myInvite = null;
    _changed();
  }

  Future<void> join(String input) async {
    final code = normalize(input);
    if (code.length != 8) throw SocialException(tr('Kodenya 8 huruf/angka, contoh K7QM-2XPD.', 'The code has 8 letters or digits, for example K7QM-2XPD.'));
    if (code == myInvite?.code) throw SocialException(tr('Itu kodemu sendiri. Minta kode dari temanmu.', 'That is your own code. Ask your friend for theirs.'));
    if (!online) throw SocialException(tr('Belum tersambung ke internet. Coba lagi sebentar.', 'Not connected to the internet yet. Try again in a moment.'));
    joining.removeWhere((i) => i.code == code);
    final i = await _invite(code, _id());
    if (!await _askJoin(i)) throw SocialException(tr('Belum tersambung ke internet. Coba lagi sebentar.', 'Not connected to the internet yet. Try again in a moment.'));
    joining.add(i);
    _changed();
  }

  Future<bool> _askJoin(Invite i) async {
    final box = await _aes.encrypt(utf8.encode(jsonEncode({'t': 'req', 'r': i.nonce, 'k': base64.encode(_pub!), ..._card()})), secretKey: i.key);
    return _relay?.publish(i.topic, [2, ...box.concatenation()]) ?? false;
  }

  void cancelJoin(Invite i) {
    joining.remove(i);
    _changed();
  }

  Future<void> accept(Friend f) async {
    if (friends.length >= maxFriends) throw SocialException(tr('Daftar teman sudah penuh.', 'Your friend list is full.'));
    f.state = FriendState.active;
    _gone.remove(f.id);
    final proof = f.proof;
    f.proof = null;
    _sendKept(f, {'t': 'acc', 'r': proof, ..._card()}, withKey: true);
    progress.record(Act.addFriend);
    _changed();
  }

  void reject(Friend f) {
    _friends.remove(f);
    _changed();
  }

  void remove(Friend f) {
    if (!f.bot) {
      _gone[f.id] = (f.pub, DateTime.now());
      if (_gone.length > _maxGone) _gone.remove(_gone.keys.first);
      _bye(f.id);
    }
    _drop(f);
  }

  void _bye(String id) => _sendTo(id, {'i': _id(), 'a': DateTime.now().millisecondsSinceEpoch, 't': 'bye'}).ignore();

  void _drop(Friend f) {
    _friends.remove(f);
    _msgs.remove(f.id);
    _outbox.removeWhere((o) => o.to == f.id);
    if (walkieTo == f.id) walkieTo = null;
    _changed();
  }

  // ── Kirim ke teman ──────────────────────────────────────────
  static final actions = {'hug': tr('Pelukan', 'Hug'), 'pinch': tr('Cubitan', 'Pinch'), 'miss': tr('Kangen', 'Miss you'), 'sip': tr('Ajakan minum', 'Invited to drink')};

  void sendAction(Friend f, String kind) {
    _add(f, SocialMsg(id: _sendKept(f, {'t': kind}), kind: kind, me: true, at: DateTime.now()));
    if (kind == 'hug') progress.record(Act.hug);
    if (kind == 'pinch') progress.record(Act.pinch);
    if (kind == 'miss' || kind == 'sip') progress.record(Act.message);
    _reward(f, kind);
  }

  void sendText(Friend f, String text) {
    final t = clean(text, maxText);
    if (t.isEmpty) return;
    _add(f, SocialMsg(id: _sendKept(f, {'t': 'text', 'x': t}), kind: 'text', text: t, me: true, at: DateTime.now()));
    progress.record(Act.message);
    _reward(f, 'text');
  }

  void sendVoice(Friend f, VoiceClip clip) {
    _add(f, SocialMsg(id: _sendKept(f, {'t': 'voice', 'v': base64.encode(clip.pcm)}), kind: 'voice', me: true, at: DateTime.now(), voice: clip));
    progress.record(Act.walkie);
    _reward(f, 'voice');
  }

  // ── Permainan berdua ────────────────────────────────────────
  static const keptDrawings = 12;
  bool canPlay(Friend f) => f.bot || f.plays;

  void playSuit(Friend f, int hand) {
    _add(f, SocialMsg(id: _sendKept(f, {'t': 'suit', 'v': hand}), kind: 'suit', text: Suit(hand, null).text, me: true, at: DateTime.now()));
    _played(f);
  }

  void answerSuit(Friend f, SocialMsg m, int hand) {
    final s = Suit.parse(m.text);
    if (m.me || m.kind != 'suit' || s.mine != null) return;
    _settle(f, m, Suit(hand, s.theirs));
    _sendKept(f, {'t': 'sj', 'g': m.id, 'v': hand});
    _played(f);
  }

  void _settle(Friend f, SocialMsg m, Suit s) {
    m.text = s.text;
    if (s.result > 0) f.won++;
    if (s.result < 0) f.lost++;
  }

  void sendDrawing(Friend f, int word, Coretan c) {
    final s = c.encode();
    _add(f, SocialMsg(id: _sendKept(f, {'t': 'draw', 'w': word, 's': s}), kind: 'draw', text: TebakGambar(word, const [], s).text, me: true, at: DateTime.now()));
    _played(f);
  }

  void guessDrawing(Friend f, SocialMsg m, int word) {
    final g = TebakGambar.parse(m.text);
    if (m.me || m.kind != 'draw' || g.done) return;
    final n = g.guess(word);
    m.text = n.text;
    if (n.done) {
      _sendKept(f, {'t': 'dg', 'g': m.id, 'x': n.guesses});
      _played(f);
    }
    _changed();
  }

  void _played(Friend f) {
    progress.record(Act.play);
    _reward(f, 'play');
  }

  SocialMsg? _mine(Friend f, String kind, Object? id) => _msgs[f.id]?.where((m) => m.me && m.kind == kind && m.id == id).firstOrNull;

  // ── Pasangan ────────────────────────────────────────────────
  void askCouple(Friend f) {
    if (partner != null) throw SocialException(tr('Kamu masih berpasangan dengan ${partner!.name}.', 'You are still partners with ${partner!.name}.'));
    if (f.couple == CoupleState.asked) return acceptCouple(f);
    f.couple = CoupleState.asking;
    _sendKept(f, {'t': 'cq'});
    _changed();
  }

  void acceptCouple(Friend f) {
    if (partner != null) throw SocialException(tr('Kamu masih berpasangan dengan ${partner!.name}.', 'You are still partners with ${partner!.name}.'));
    if (f.couple != CoupleState.asked) return;
    final now = DateTime.now();
    _sendKept(f, {'t': 'ca', 's': now.millisecondsSinceEpoch});
    _becomeCouple(f, now);
  }

  void endCouple(Friend f) {
    if (f.couple == CoupleState.none) return;
    _sendKept(f, {'t': 'cx'});
    _resetCouple(f);
    _changed();
  }

  void _becomeCouple(Friend f, DateTime since) {
    // Permintaan lain yang masih menggantung dibatalkan
    for (final o in _friends.where((o) => o != f && o.couple != CoupleState.none)) {
      _sendKept(o, {'t': 'cx'});
      _resetCouple(o);
    }
    f
      ..couple = CoupleState.active
      ..coupleSince = since;
    _changed();
    _progressChanged(); // pasangan baru: beri tahu minum hari ini
    onCouple?.call(f);
  }

  void _resetCouple(Friend f) => f
    ..couple = CoupleState.none
    ..coupleSince = null
    ..love = 0
    ..answers = {}
    ..asked = {}
    ..glasses = 0
    ..glassesDay = '';

  int get questionDay => DateTime.now().toUtc().add(const Duration(hours: 7)).difference(DateTime.utc(2026)).inDays;
  static String questionOn(int day) => (Lang.en ? coupleQuestionsEn : coupleQuestions)[day % coupleQuestions.length];
  String get question => questionOn(questionDay);
  static DateTime dateOf(int day) => DateTime(2026, 1, 1 + day);

  /// Jawaban yang terlewat masih bisa disusulkan selama ini.
  static const lateDays = 7, keptAnswers = 60;
  bool canAnswer(Friend f, int day) => f.couple == CoupleState.active && day <= questionDay && questionDay - day < lateDays && f.answers[day]?.$1 == null;

  void _store(Friend f, int d, String? mine, String? theirs) {
    f.answers[d] = (mine, theirs);
    f.asked[d] ??= questionOn(d);
    while (f.answers.length > keptAnswers) {
      final old = f.answers.keys.reduce(min);
      f.answers.remove(old);
      f.asked.remove(old);
    }
  }

  // ── Tanggal jadian ──────────────────────────────────────────
  static final oldest = DateTime(1950);
  static bool _dateOk(DateTime d) => !d.isBefore(oldest) && !d.isAfter(DateTime.now());

  /// Hari ini dihitung hari ke-1, menurut tanggal, bukan jam.
  static int daysSince(DateTime d) {
    final n = DateTime.now();
    return max(1, DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays + 1);
  }

  void setSince(Friend f, DateTime d) {
    if (f.couple != CoupleState.active || !_dateOk(d)) return;
    f.coupleSince = d;
    _sendKept(f, {'t': 'cd', 'y': d.year, 'm': d.month, 'd': d.day});
    _changed();
  }

  // ── Minum bareng ────────────────────────────────────────────
  /// Gelas pasangan hari ini, null bila belum ada kabar.
  int? glassesOf(Friend f) => f.glassesDay == progress.today ? f.glasses : null;
  String _waterTold = '';
  void _progressChanged() {
    final p = partner, now = '${progress.today} ${progress.count(Act.water)} ${p?.id}';
    if (now == _waterTold) return;
    _waterTold = now;
    if (p != null) _sendNow(p, {'t': 'hi', ..._card(p)});
  }

  void answer(Friend f, String text, {int? day}) {
    final t = clean(text, maxText);
    if (t.isEmpty || f.couple != CoupleState.active) return;
    final d = day ?? questionDay, first = f.answers[d]?.$1 == null;
    if (day != null && !canAnswer(f, d)) return;
    _store(f, d, t, f.answers[d]?.$2);
    _sendKept(f, {'t': 'qa', 'd': d, 'x': t});
    if (first) {
      progress.record(Act.answer);
      _reward(f, 'qa');
    }
    _changed();
  }

  // ── Teman latihan ───────────────────────────────────────────
  void addPractice() {
    if (_friends.any((f) => f.bot)) return;
    _friends.add(Friend(id: 'latihan', pub: Uint8List(0), name: 'Piko', color: 'abu', ears: 'beruang', tail: 'beruang', hat: 'topi', plays: true, level: 3, mood: MoodType.happy.index, bot: true));
    _changed();
  }

  void _botReply(Friend f, Map<String, Object?> m) {
    Map<String, Object?>? r = switch (m['t']) {
      'text' => {'t': 'text', 'x': [tr('Hehe, iya juga ya!', 'Hehe, true!'), tr('Wah, cerita lagi dong.', 'Oh, tell me more.'), tr('Aku setuju banget.', 'I totally agree.'), tr('Semangat ya hari ini!', 'Have a great day!'), tr('Aku lagi rebahan nih, kamu?', 'I\'m just lying down, you?')][_rng.nextInt(5)]},
      'hug' => {'t': 'hug'},
      'pinch' => {'t': 'text', 'x': tr('Aduh, geli!', 'Hey, that tickles!')},
      'miss' => {'t': 'miss'},
      'sip' => {'t': 'text', 'x': tr('Siap, aku minum dulu!', 'Okay, drinking now!')},
      'voice' => {'t': 'voice', 'v': base64.encode(VoiceClip.meow().pcm)},
      'cq' => {'t': 'ca', 's': DateTime.now().millisecondsSinceEpoch},
      'qa' => {'t': 'qa', 'd': m['d'], 'x': tr('Yang penting bareng kamu.', 'As long as it\'s with you.')},
      'suit' => {'t': 'sj', 'g': m['i'], 'v': _rng.nextInt(3)},
      'draw' => {'t': 'dg', 'g': m['i'], 'x': [if (_rng.nextInt(3) == 0) ((m['w'] as int) + 1) % TebakGambar.words.length, m['w']]},
      _ => null,
    };
    Timer(const Duration(milliseconds: 1500), () {
      if (_disposed || !_friends.contains(f)) return;
      _ack(f, m['i'] as String);
      if (m['t'] == 'sip') {
        f.glasses = (glassesOf(f) ?? 0) + 1;
        f.glassesDay = progress.today;
      }
      void say(Map<String, Object?> r) => _handle(f, {'i': _id(), 'a': DateTime.now().millisecondsSinceEpoch, ...r});
      if (r != null) say(r);
      if (m['t'] == 'draw') {
        final (w, c) = TebakGambar.practice(_rng);
        say({'t': 'draw', 'w': w, 's': c.encode()});
      }
    });
  }

  // ── Protokol ────────────────────────────────────────────────
  static String _hex(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  String _id() => _hex(List.generate(8, (_) => _rng.nextInt(256)));
  Future<String> _idOf(List<int> pub) async => _hex((await Sha256().hash(pub)).bytes.sublist(0, 16));
  static String _inbox(String id) => '$_root/k/$id';

  /// Buang karakter kendali dan batasi panjang: berlaku untuk masukan sendiri dan kiriman orang.
  static String clean(Object? s, int max) {
    if (s is! String) return '';
    final t = s.replaceAll(RegExp(r'[\u0000-\u0009\u000b-\u001f\u007f\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '').trim();
    return String.fromCharCodes(t.runes.take(max));
  }

  /// Jumlah minum hanya ikut ke pasangan.
  Map<String, Object?> _card([Friend? to]) => {
        'n': nickname, 'c': device.bodyColor, 'e': device.ears, 'w': device.tail, 'ht': device.hat, 'of': device.outfit, 'pl': 1, 'l': progress.level, 'm': (device.mood == MoodType.thinking ? MoodType.idle : device.mood).index, // aplikasi sebelum 1.5 belum kenal wajah mikir
        if (_push != null) 'p': _push,
        if (to?.couple == CoupleState.active) ...{'g': progress.count(Act.water), 'gd': progress.today},
      };

  void _readCard(Friend f, Map m) {
    final n = clean(m['n'], 20);
    if (n.isNotEmpty) f.name = n;
    if (BotjahDevice.bodyColors.contains(m['c'])) f.color = m['c'] as String;
    if (BotjahDevice.earNames.containsKey(m['e'])) f.ears = m['e'] as String;
    if (BotjahDevice.tailNames.containsKey(m['w'])) f.tail = m['w'] as String;
    if (Aksesori.isHat(m['ht'])) f.hat = m['ht'] as String;
    if (Aksesori.isOutfit(m['of'])) f.outfit = m['of'] as String;
    f.plays = m['pl'] == 1;
    if (m['l'] is int) f.level = (m['l'] as int).clamp(1, Progress.levels.length);
    if (m['m'] is int) f.mood = (m['m'] as int).clamp(0, MoodType.values.length - 1);
    final push = m['p'];
    if (push is String && RegExp(r'^[\w:-]{0,500}$').hasMatch(push)) f.push = push;
    if (m['g'] is int && f.couple == CoupleState.active) {
      f.glasses = (m['g'] as int).clamp(0, 99);
      f.glassesDay = clean(m['gd'], 10);
    }
  }

  Future<SecretKey> _keyFor(String id, List<int> pub) async => _keys[id] ??= await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: await _x.sharedSecretKey(keyPair: _pair!, remotePublicKey: SimplePublicKey(pub, type: KeyPairType.x25519)),
        nonce: utf8.encode('botjah-teman-1'),
        info: utf8.encode(([myId, id]..sort()).join()),
      );

  /// [1][id pengirim 16][isi] atau [3][kunci publik 32][isi] untuk perkenalan.
  Future<List<int>?> _pack(String to, Map<String, Object?> body, bool withKey) async {
    final f = _friends.where((f) => f.id == to).firstOrNull;
    final pub = f?.pub ?? _gone[to]?.$1;
    if (pub == null || (f?.bot ?? false) || _pair == null) return null;
    final key = await _keyFor(to, pub);
    final box = await _aes.encrypt(utf8.encode(jsonEncode(body)), secretKey: key, aad: utf8.encode('$myId>$to'));
    final head = withKey ? [3, ..._pub!] : [1, for (var i = 0; i < 32; i += 2) int.parse(myId.substring(i, i + 2), radix: 16)];
    return [...head, ...box.concatenation()];
  }

  Future<bool> _sendTo(String to, Map<String, Object?> body, {bool withKey = false}) async {
    final d = await _pack(to, body, withKey);
    return d != null && (_relay?.publish(_inbox(to), d) ?? false);
  }

  /// Belum ada tanda terima: aplikasinya sedang tertutup, jadi HP-nya dibangunkan. Dua kali percobaan.
  void _wake(Friend f, _Out o, bool withKey, [int tries = 2]) => Timer(pushAfter * (3 - tries) * (3 - tries), () async {
        if (_disposed || pusher == null || f.push.isEmpty || !_outbox.contains(o)) return;
        final address = f.push;
        try {
          final d = base64.encode(await _pack(f.id, o.body, withKey) ?? const []);
          if (!await pusher!(address, d.length > 3500 ? '' : d) && f.push == address) {
            f.push = '';
            _changed();
          }
        } catch (_) {
          if (tries > 1) _wake(f, o, withKey, tries - 1);
        }
      });

  /// Sekali kirim, boleh hilang (status daring).
  void _sendNow(Friend f, Map<String, Object?> body) => _sendTo(f.id, {'i': _id(), 'a': DateTime.now().millisecondsSinceEpoch, ...body}).ignore();

  /// Disimpan sampai temannya mengonfirmasi, walau aplikasi ditutup.
  String _sendKept(Friend f, Map<String, Object?> body, {bool withKey = false}) {
    final id = _id(), now = DateTime.now();
    final m = <String, Object?>{'i': id, 'a': now.millisecondsSinceEpoch, ...body, if (withKey) '_k': true};
    if (f.bot) {
      _botReply(f, m);
    } else {
      final o = _Out(f.id, id, m, now);
      _outbox.add(o);
      if (pusher != null) _wake(f, o, withKey);
      if (_outbox.length > 200) _outbox.removeAt(0);
      _sendTo(f.id, m, withKey: withKey).ignore();
    }
    return id;
  }

  void _flush([String? to]) {
    final old = DateTime.now().subtract(const Duration(days: 7));
    _outbox.removeWhere((o) => o.at.isBefore(old));
    for (final o in _outbox.where((o) => to == null || o.to == to)) {
      _sendTo(o.to, o.body, withKey: o.body['_k'] == true).ignore();
    }
    joining.removeWhere((i) => !i.valid);
    if (to == null) {
      for (final e in _gone.entries) {
        if (e.value.$2.isAfter(old)) _bye(e.key);
      }
      for (final i in joining) {
        _askJoin(i).ignore();
      }
    }
  }

  void hello({bool ask = false, bool away = false}) {
    if (!online) return;
    for (final f in friends) {
      _sendNow(f, {'t': 'hi', if (ask) 'q': 1, if (away) 'z': 1, ..._card(f)});
    }
  }

  String _look = '';
  String get _lookNow => '${device.bodyColor}${device.ears}${device.tail}${device.hat}${device.outfit}';
  void _deviceChanged() {
    final l = _lookNow;
    if (l != _look) hello();
    _look = l;
  }

  Future<void> _onData(String topic, Uint8List d) async {
    if (_pair == null || d.isEmpty || d.length > 420000) return;
    final inv = myInvite;
    if (d[0] == 2) {
      if (inv == null || !inv.valid || topic != inv.topic) return;
      return _onRequest(await _open(d.sublist(1), inv.key));
    }
    if (topic != _inbox(myId)) return;
    if (d[0] == 1 && d.length > 45) {
      final id = _hex(d.sublist(1, 17)), f = _friends.where((f) => f.id == id && f.state == FriendState.active).firstOrNull;
      if (f == null) {
        final g = _gone[id];
        if (g == null) return; // bukan teman: abaikan
        // Dia belum tahu sudah dihapus. Isinya dibuka dulu untuk memastikan ini benar dari dia.
        final m = await _open(d.sublist(17), await _keyFor(id, g.$1), aad: '$id>$myId');
        if (m['t'] == 'bye') {
          _gone.remove(id);
          _changed();
        } else {
          _bye(id);
        }
        return;
      }
      final m = await _open(d.sublist(17), await _keyFor(id, f.pub), aad: '$id>$myId');
      if (_friends.contains(f)) _handle(f, m);
    } else if (d[0] == 3 && d.length > 61) {
      final pub = Uint8List.fromList(d.sublist(1, 33)), id = await _idOf(pub);
      if (_friends.any((f) => f.id == id && f.state == FriendState.active)) {
        final f = _friends.firstWhere((f) => f.id == id);
        return _handle(f, await _open(d.sublist(33), await _keyFor(id, pub), aad: '$id>$myId'));
      }
      final m = await _open(d.sublist(33), await _keyFor(id, pub), aad: '$id>$myId');
      // Hanya diterima bila memuat bukti dari permintaan yang memang saya kirim
      final i = joining.where((i) => i.nonce.isNotEmpty && i.nonce == m['r']).firstOrNull;
      if (m['t'] != 'acc' || i == null) {
        _keys.remove(id);
        return;
      }
      joining.remove(i);
      _friends.removeWhere((f) => f.id == id);
      _gone.remove(id);
      final f = Friend(id: id, pub: pub, name: tr('Teman', 'Friend'));
      _readCard(f, m);
      _friends.add(f);
      progress.record(Act.addFriend);
      _handle(f, m);
      _sendNow(f, {'t': 'hi', 'q': 1, ..._card()});
    }
  }

  Future<Map<String, Object?>> _open(List<int> data, SecretKey key, {String aad = ''}) async {
    final plain = await _aes.decrypt(SecretBox.fromConcatenation(data, nonceLength: 12, macLength: 16), secretKey: key, aad: utf8.encode(aad));
    return Map<String, Object?>.from(jsonDecode(utf8.decode(plain)) as Map);
  }

  Future<void> _onRequest(Map<String, Object?> m) async {
    if (m['t'] != 'req' || m['k'] is! String || m['r'] is! String) return;
    final pub = base64.decode(m['k'] as String);
    if (pub.length != 32) return;
    final id = await _idOf(pub);
    if (id == myId) return;
    var f = _friends.where((f) => f.id == id).firstOrNull;
    if (f?.state == FriendState.active) {
      // Sudah berteman di sisi ini (misalnya temannya menghapus lalu menambah lagi)
      _sendKept(f!, {'t': 'acc', 'r': m['r'], ..._card()}, withKey: true);
      return;
    }
    if (f == null) {
      if (requests.length >= 10) return;
      f = Friend(id: id, pub: pub, name: tr('Teman', 'Friend'), state: FriendState.incoming);
      _friends.add(f);
      _readCard(f, m);
      onEvent?.call(SocialEvent(f, 'req', tr('${f.name} ingin berteman', '${f.name} wants to be friends')));
    }
    f.proof = clean(m['r'], 40);
    _changed();
  }

  void _ack(Friend f, String id) {
    _outbox.removeWhere((o) => o.id == id && o.to == f.id);
    for (final m in _msgs[f.id] ?? const <SocialMsg>[]) {
      if (m.id == id) m.delivered = true;
    }
    _changed();
  }

  void _handle(Friend f, Map<String, Object?> m) {
    final t = m['t'], id = clean(m['i'], 40), now = DateTime.now();
    if (t is! String || id.isEmpty || m['a'] is! int) return;
    var at = DateTime.fromMillisecondsSinceEpoch((m['a'] as int).clamp(0, 1 << 45));
    if (at.isAfter(now)) at = now;
    if (f.lastSeen == null || at.isAfter(f.lastSeen!)) f.lastSeen = at;

    if (t == 'ok') return _ack(f, clean(m['o'], 40));
    if (t == 'hi') {
      _readCard(f, m);
      if (m['z'] == 1) f.lastSeen = at.subtract(const Duration(minutes: 5));
      if (m['q'] == 1 && now.difference(at).inMinutes < 2) _sendNow(f, {'t': 'hi', ..._card(f)});
      // Temannya baru muncul: kirim ulang yang belum sampai
      if (now.difference(at).inMinutes < 2 && m['z'] != 1) _flush(f.id);
      return _changed();
    }
    if (t == 'bye') {
      onEvent?.call(SocialEvent(f, 'bye', tr('${f.name} keluar dari daftar temanmu', '${f.name} left your friend list')));
      return _drop(f);
    }
    if (!f.bot) online ? _sendNow(f, {'t': 'ok', 'o': id}) : _late.add((f.id, id));
    if (_seen.contains(id)) return; // kiriman ulang
    _seen.add(id);
    if (_seen.length > 300) _seen.removeAt(0);

    void news(String kind, String say) => onEvent?.call(SocialEvent(f, kind, say));
    void got(String kind, String text, {VoiceClip? voice, required String say}) {
      _add(f, SocialMsg(id: id, kind: kind, text: text, me: false, at: at, voice: voice));
      if (openChat != f.id || !_foreground) f.unread++;
      _reward(f, 'in-$kind');
      onEvent?.call(SocialEvent(f, kind, say));
    }

    switch (t) {
      case 'hug' || 'pinch' || 'miss' || 'sip':
        got(t, '', say: switch (t) { 'hug' => tr('${f.name} memelukmu', '${f.name} hugged you'), 'pinch' => tr('${f.name} mencubitmu', '${f.name} pinched you'), 'sip' => tr('${f.name} mengajakmu minum', '${f.name} invites you to drink'), _ => tr('${f.name} kangen kamu', '${f.name} misses you') });
      case 'cd':
        final y = m['y'], mo = m['m'], d = m['d'];
        if (f.couple != CoupleState.active || y is! int || mo is! int || d is! int || y < 1950 || y > 9999 || mo < 1 || mo > 12 || d < 1 || d > 31) break;
        final since = DateTime(y, mo, d);
        if (since.month != mo || !_dateOk(since)) break;
        f.coupleSince = since;
        onEvent?.call(SocialEvent(f, 'cd', tr('${f.name} menyetel tanggal jadian kalian', '${f.name} set your anniversary')));
      case 'text':
        final x = clean(m['x'], maxText);
        if (x.isNotEmpty) got('text', x, say: x);
      case 'voice':
        final v = m['v'];
        if (v is! String || v.length > VoiceReceiver.maxBytes * 4 / 3 + 8) return;
        got('voice', '', voice: VoiceClip(base64.decode(v)), say: tr('${f.name} mengirim suara', '${f.name} sent a voice message'));
      case 'suit':
        final v = Suit.hand(m['v']);
        if (v != null) got('suit', Suit(null, v).text, say: tr('${f.name} mengajakmu suit', '${f.name} challenges you to rock paper scissors'));
      case 'sj':
        final g = _mine(f, 'suit', m['g']), v = Suit.hand(m['v']);
        if (g == null || v == null || Suit.parse(g.text).done) break;
        final s = Suit(Suit.parse(g.text).mine, v);
        _settle(f, g, s);
        _reward(f, 'in-play');
        news('play', switch (s.result) { 1 => tr('Kamu menang suit lawan ${f.name}!', 'You beat ${f.name} at rock paper scissors!'), 0 => tr('Suit dengan ${f.name} seri', 'Rock paper scissors with ${f.name}: a draw'), _ => tr('${f.name} menang suit', '${f.name} won rock paper scissors') });
      case 'draw':
        final w = m['w'], c = Coretan.parse(m['s']);
        if (w is! int || w < 0 || w >= TebakGambar.words.length || c == null) break;
        got('draw', TebakGambar(w, const [], m['s'] as String).text, say: tr('${f.name} menggambar sesuatu. Tebak, yuk!', '${f.name} drew something. Take a guess!'));
      case 'dg':
        final g = _mine(f, 'draw', m['g']), x = m['x'];
        if (g == null || x is! List || x.isEmpty || x.length > TebakGambar.chances || x.any((v) => v is! int) || TebakGambar.parse(g.text).done) break;
        final d = TebakGambar.parse(g.text), n = TebakGambar(d.word, List<int>.from(x), d.drawing);
        g.text = n.text;
        _reward(f, 'in-play');
        news('play', n.solved ? tr('${f.name} berhasil menebak gambarmu!', '${f.name} guessed your drawing!') : tr('${f.name} belum berhasil menebak gambarmu', '${f.name} could not guess your drawing'));
      case 'cq':
        if (f.couple == CoupleState.asking && partner == null) {
          _sendKept(f, {'t': 'ca', 's': at.millisecondsSinceEpoch});
          _becomeCouple(f, at);
          onEvent?.call(SocialEvent(f, 'couple', tr('Kamu dan ${f.name} sekarang berpasangan', 'You and ${f.name} are now partners')));
        } else if (f.couple == CoupleState.none) {
          f.couple = CoupleState.asked;
          onEvent?.call(SocialEvent(f, 'cq', tr('${f.name} ingin jadi pasanganmu', '${f.name} wants to be your partner')));
        }
      case 'ca':
        if (f.couple != CoupleState.asking) break;
        final s = m['s'];
        _becomeCouple(f, s is int ? DateTime.fromMillisecondsSinceEpoch(s.clamp(0, now.millisecondsSinceEpoch)) : now);
        onEvent?.call(SocialEvent(f, 'couple', tr('Kamu dan ${f.name} sekarang berpasangan', 'You and ${f.name} are now partners')));
      case 'cx':
        if (f.couple == CoupleState.none) break;
        final was = f.couple;
        _resetCouple(f);
        onEvent?.call(SocialEvent(f, 'cx', switch (was) { CoupleState.active => tr('${f.name} mengakhiri status pasangan', '${f.name} ended the partner status'), CoupleState.asked => tr('${f.name} membatalkan ajakan jadi pasangan', '${f.name} cancelled the partner invitation'), _ => tr('${f.name} belum bisa jadi pasanganmu', '${f.name} can\'t be your partner yet') }));
      case 'qa':
        final d = m['d'], x = clean(m['x'], maxText);
        if (f.couple != CoupleState.active || d is! int || (d - questionDay).abs() > 7 || x.isEmpty) break;
        final first = f.answers[d]?.$2 == null;
        _store(f, d, f.answers[d]?.$1, x);
        if (first) {
          _reward(f, 'in-qa');
          onEvent?.call(SocialEvent(f, 'qa', d == questionDay ? tr('${f.name} sudah menjawab pertanyaan hari ini', '${f.name} answered today\'s question') : tr('${f.name} menyusulkan jawaban', '${f.name} added a late answer')));
        }
      case 'acc':
        _readCard(f, m);
        onEvent?.call(SocialEvent(f, 'acc', tr('Kamu dan ${f.name} sekarang berteman', 'You and ${f.name} are now friends')));
    }
    _changed();
  }

  /// Kedekatan naik dari kiriman dua arah, dibatasi 3 kali per jenis per hari.
  void _reward(Friend f, String kind) {
    final t = progress.today;
    if (f.bondDate != t) {
      f.bondDate = t;
      f.bondDay = {};
    }
    final n = f.bondDay[kind] = (f.bondDay[kind] ?? 0) + 1;
    if (n > 3) return;
    final xp = kind.endsWith('qa') ? 15 : kind.endsWith('voice') ? 8 : 5;
    f.bond += xp;
    if (f.couple == CoupleState.active) f.love += xp;
    _changed();
  }

  void _add(Friend f, SocialMsg m) {
    final l = _msgs[f.id] ??= [];
    l.add(m);
    if (m.kind == 'draw') {
      for (final o in l.where((m) => m.kind == 'draw').toList().reversed.skip(keptDrawings)) {
        o.text = TebakGambar.parse(o.text).withoutDrawing.text;
      }
    }
    if (l.length > 100) l.removeAt(0);
    _changed();
  }

  void read(Friend f) {
    if (f.unread == 0) return;
    f.unread = 0;
    _changed();
  }

  // ── Simpan ──────────────────────────────────────────────────
  Timer? _saving;
  void _changed({bool save = true}) {
    if (_disposed) return;
    progress.setContext(friend: friends.isNotEmpty, couple: partner != null, virtual: device.isDemo);
    notifyListeners();
    if (save) _saving ??= Timer(const Duration(milliseconds: 200), saveNow);
  }

  Future<void> saveNow() async {
    _saving?.cancel();
    _saving = null;
    Future<List<Object>> pack(Invite i) async => [i.code, i.topic, base64.encode(await i.key.extractBytes()), i.until.millisecondsSinceEpoch, i.nonce];
    final keys = [for (final i in [...joining]) await pack(i)], mine = myInvite == null ? null : await pack(myInvite!);
    final data = jsonEncode({
      'f': [for (final f in _friends) f.toJson()],
      // Suara tidak disimpan ke penyimpanan
      'm': {for (final e in _msgs.entries) e.key: [for (final m in e.value) if (m.kind != 'voice') m.toJson()]},
      'o': [for (final o in _outbox) if (o.body['t'] != 'voice') [o.to, o.id, o.body, o.at.millisecondsSinceEpoch]],
      's': _seen,
      'x': {for (final e in _gone.entries) e.key: [base64Url.encode(e.value.$1), e.value.$2.millisecondsSinceEpoch]},
      'j': keys,
      'v': mine,
    });
    await (await SharedPreferences.getInstance()).setString('social', data);
  }

  @override
  void dispose() {
    _disposed = true;
    _saving?.cancel();
    _beat?.cancel();
    _relay?.close();
    device.removeListener(_deviceChanged);
    progress.removeListener(_progressChanged);
    super.dispose();
  }
}
