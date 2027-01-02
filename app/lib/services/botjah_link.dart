import 'aman.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import 'ble_service.dart';
import 'inbox.dart';
import 'net_link.dart';
import 'relay.dart';
import 'social.dart' show SeedStore, Social;
import 'updates.dart';
import 'virtual_botjah.dart';
import 'voice_clip.dart';

/// Kunci internet BOTJAH dan nomor HP ini, disimpan terenkripsi.
class LinkKeyStore implements SeedStore {
  static const _name = 'kunci_alat';
  final _s = const FlutterSecureStorage();
  @override
  Future<String?> read() async => kIsWeb ? null : await _s.read(key: _name);
  @override
  Future<void> write(String? v) async {
    if (kIsWeb) return;
    v == null ? await _s.delete(key: _name) : await _s.write(key: _name, value: v);
  }
}

/// Satu pintu untuk semua layar: perintah diteruskan ke BOTJAH virtual (mode
/// tanpa alat) atau ke alat asli lewat BLE.
class BotjahLink extends ChangeNotifier with Aman {
  final BleService ble;
  final BotjahDevice device;
  final VirtualBotjah virtual;
  final Inbox inbox;
  late final VoiceReceiver _voice = VoiceReceiver(onClip: (c) => inbox.add(InboxItem.voice(c, sample: demo)));

  BotjahLink({required this.ble, required this.device, VirtualBotjah? virtual, Inbox? inbox, SeedStore? keys, Relay Function(String)? relay})
      : _keys = keys ?? LinkKeyStore(),
        _makeRelay = relay ?? ((id) => MqttRelay(url: Uri.parse(Social.brokerUrl), clientId: id)),
        virtual = virtual ?? VirtualBotjah(),
        inbox = inbox ?? Inbox() {
    this.virtual.onStatusUpdate = (s) {
      if (demo) device.updateFromStatus(s);
    };
    ble.onStatusUpdate = (s) {
      if (!demo) device.updateFromStatus(s);
    };
    this.virtual.onDeviceEvent = (d) {
      if (demo) _onEvent(d);
    };
    this.virtual.onVoiceData = (d) {
      if (demo) _voice.add(d);
    };
    ble.onDeviceEvent = (d) {
      if (!demo) _onEvent(d);
    };
    ble.onVoiceData = (d) {
      if (!demo) _voice.add(d);
    };
    ble.onInfo = (d) => device.setInfo(DeviceInfo.parse(d));
    ble.onLook = (d) {
      final l = Look.parse(d);
      if (l != null) device.adopt(l);
    };
    ble.onWifi = _onWifi;
    ble.viaNet = (k, d) => !demo && (net?.send(k, d) ?? false);
    this.virtual.onWifi = (i, l, done) {
      if (!demo) return;
      if (i != null) wifi = i;
      if (l != null) networks = l;
      if (done) scanning = false;
      notifyListeners();
    };
    ble.addListener(_bleChanged);
    device.addListener(_apply);
    this.virtual.addListener(notifyListeners);
    _apply();
  }

  List<int>? _water, _meals;
  (int?, int?) Function()? needs; // menit sampai lapar dan haus

  /// Jadwal minum untuk BOTJAH. Diingat dan dikirim lagi tiap tersambung.
  void setWater(List<int> payload) {
    _water = payload;
    if (demo) return virtual.setWater(payload);
    if (isConnected) ble.sendWater(payload);
  }

  void setMeals(List<int> payload) {
    _meals = payload;
    if (demo) return virtual.setMeals(payload);
    if (isConnected) ble.sendWater(payload);
  }

  /// Kapan BOTJAH mulai terlihat lapar atau haus.
  void syncNeeds() {
    final n = needs?.call();
    if (n == null) return;
    if (demo) return virtual.setNeeds(n.$1, n.$2);
    if (isConnected) ble.sendNeeds(n.$1, n.$2);
  }

  /// Bahasa tulisan di layar alat.
  void syncLanguage() {
    if (!demo && isConnected) ble.sendLanguage(Lang.en);
  }

  /// Pengguna makan: BOTJAH ikut makan.
  void eat(int meals) => demo ? virtual.eat() : ble.sendEat(meals);

  /// Pengguna minum segelas: BOTJAH ikut minum.
  void drink(int glasses) => demo ? virtual.drink() : ble.sendDrink(glasses);

  void _onEvent(List<int> d) {
    if (d.isEmpty) return;
    switch (d[0]) {
      case 0 || 1 || 2:
        inbox.add(InboxItem.action(d[0], sample: demo));
      case evVoiceStart:
        stopTalking();
        _voice.start();
      case evVoiceStop:
        stopTalking();
      case evVow:
        onVow?.call();
      case evListen:
        _playFriends();
      case evVoiceEnd:
        _voice.end(d.length >= 4 ? d[1] | d[2] << 8 | d[3] << 16 : null);
    }
  }

  bool get demo => device.isDemo;
  bool get isConnected => demo || ble.isConnected || viaInternet;
  bool _wasConnected = false;

  // ── Internet ────────────────────────────────────────────────
  final SeedStore _keys;
  final Relay Function(String) _makeRelay;
  NetLink? net;

  /// BOTJAH sedang dijangkau lewat internet.
  bool get viaInternet => !demo && (net?.live ?? false);

  /// Keadaan Wi-Fi alat, terakhir dibaca lewat Bluetooth. null: belum pernah, atau firmware lama.
  WifiInfo? wifi;
  List<WifiNet> networks = const [];
  bool scanning = false;
  bool get canSetWifi => demo ? virtual.bluetooth : ble.hasWifi;

  /// Firmware 4.9 ke atas hanya menyalakan satu radio.
  bool get oneRadio => demo || _fw('4.9');
  bool get canUseWifi => oneRadio && canSetWifi && (wifi?.saved ?? 0) > 0;
  bool get canUseBluetooth => demo ? !virtual.bluetooth : oneRadio && viaInternet;

  /// Alat mulai ulang, lalu menyala dengan radio yang dipilih.
  Future<void> useRadio({required bool wifi}) async {
    if (demo) return virtual.useRadio(wifi: wifi);
    wifi ? await ble.sendWifi(const [4]) : net?.send(NetLink.radio, const [5]);
  }

  bool _fw(String v) => device.info != null && !Updates.newer(v, device.info!.firmware);

  /// Dipanggil sekali saat aplikasi mulai.
  Future<void> loadNet() async {
    try {
      final v = await _keys.read();
      if (v == null || demo || device.deviceMac.isEmpty) return;
      final j = jsonDecode(v) as Map;
      if (j['a'] == device.deviceMac) await _useNet(base64.decode(j['k'] as String), j['h'] as int);
    } catch (e) {
      debugPrint('[Internet] Kunci tidak terbaca');
    }
  }

  Future<void> _useNet(List<int> key, int phone) async {
    final n = net ??= NetLink(makeRelay: _makeRelay, phone: phone)
      ..onData = _onNet
      ..onChange = _netChanged;
    await n.use(key);
  }

  void _dropNet() {
    net?.dispose();
    net = null;
    wifi = null;
    _keys.write(null).ignore();
  }

  void _onNet(int kind, Uint8List d) {
    if (demo) return;
    switch (kind) {
      case NetLink.status when d.length >= 2:
        device.updateFromStatus(DeviceStatus(batteryPercent: d[0], mood: d[1]));
      case NetLink.version when device.info != null:
        device.setInfo(DeviceInfo.parse([...device.info!.bytes.take(7), ...d]));
      case NetLink.voice:
        _voice.add(d);
      case NetLink.event:
        _onEvent(d);
    }
  }

  void _netChanged() {
    final w = wifi;
    if (w != null && viaInternet != (w.state == WifiState.online)) wifi = WifiInfo(viaInternet ? WifiState.online : WifiState.searching, w.saved, w.rssi, w.key, w.name);
    if (viaInternet) {
      ble.sendTime();
      _sync();
    }
    notifyListeners();
  }

  void _onWifi(List<int> d) {
    if (demo || d.isEmpty) return;
    if (d[0] == 2 && d.length > 3) {
      final n = WifiNet(utf8.decode(d.sublist(3), allowMalformed: true), -d[1], d[2] == 1);
      if (!networks.any((x) => x.name == n.name)) networks = [...networks, n]..sort((a, b) => b.rssi - a.rssi);
    } else if (d[0] == 3) {
      scanning = false;
    } else {
      final i = WifiInfo.parse(d);
      if (i == null) return;
      wifi = i;
      if (i.saved == 0) {
        net?.dispose();
        net = null;
        _keys.write(null).ignore();
      } else {
        if (i.state != WifiState.online) net?.lost();
        _remember(i);
      }
    }
    notifyListeners();
  }

  Future<void> _remember(WifiInfo i) async {
    final phone = net?.phone ?? Random.secure().nextInt(0x7fffffff) + 1;
    await _useNet(i.key, phone);
    if (i.state == WifiState.online) net?.retry();
    try {
      await _keys.write(jsonEncode({'a': device.deviceMac, 'k': base64.encode(i.key), 'h': phone}));
    } catch (e) {
      debugPrint('[Internet] Kunci tidak tersimpan');
    }
  }

  Future<void> scanWifi() async {
    networks = const [];
    scanning = true;
    notifyListeners();
    if (demo) return virtual.scanWifi();
    if (!await ble.sendWifi(const [2])) scanning = false;
    notifyListeners();
    Timer(const Duration(seconds: 25), () {
      if (!scanning || _disposed) return;
      scanning = false;
      notifyListeners();
    });
  }

  /// Nama dan sandi dalam byte: nama paling panjang 32, sandi 8-63 atau kosong.
  Future<bool> joinWifi(String name, String password) async {
    final n = utf8.encode(name), p = utf8.encode(password);
    if (n.isEmpty || n.length > 32 || p.length > 63 || (p.isNotEmpty && p.length < 8)) return false;
    if (demo) return virtual.joinWifi(name);
    return ble.sendWifi([1, n.length, ...n, p.length, ...p]);
  }

  Future<bool> forgetWifi() async {
    if (demo) return virtual.forgetWifi();
    return ble.sendWifi(const [3]);
  }

  void setBackground(bool v) => net?.setBackground(v);

  // ── Bicara lewat speaker ────────────────────────────────────
  int _talking = 0;
  void Function(VoiceClip)? playOnPhone; // BOTJAH virtual bicara lewat speaker HP

  void stopTalking() => _talking++;

  /// Dikirim sedikit lebih cepat dari waktu putarnya: penampung di alat hanya 1 detik.
  Future<void> talk(VoiceClip clip) async {
    final me = ++_talking, pcm = clip.pcm;
    if (demo) return playOnPhone?.call(clip);
    final near = ble.isConnected;
    if (!near && !viaInternet) return;
    final chunk = near ? ble.audioChunk : 1600, ahead = near ? 450 : 800, clock = Stopwatch()..start();
    if (near) await ble.setFast(true);
    for (var i = 0; i < pcm.length && me == _talking && !_disposed; i += chunk) {
      final d = Uint8List.sublistView(pcm, i, min(i + chunk, pcm.length));
      if (near ? !await ble.sendAudio(d) : !(net?.send(NetLink.voice, d) ?? false)) break;
      final wait = (i + chunk) * 1000 ~/ VoiceClip.rate - ahead - clock.elapsedMilliseconds;
      if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    }
    if (near) await ble.setFast(false);
  }

  // ── Janji pasangan ──────────────────────────────────────────
  /// Kedua telinga BOTJAH sudah ditahan 3 detik.
  VoidCallback? onVow;

  /// Teman yang sedang diajak atau mengajak.
  String? vowFor;

  /// Firmware 4.8 ke atas bisa meminta kedua telinganya ditahan.
  bool get canVow => isConnected && (demo || viaInternet || _fw('4.8'));
  void vow(int step, [String name = '']) => demo ? null : ble.sendVow(step, name);
  void vowDone(String name) => demo ? virtual.vowDone(name) : canVow ? ble.sendVowDone(name) : notifyMessage(name, tr('Resmi jadi pasanganmu!', 'is now your partner!'));
  bool _disposed = false;

  void _apply() {
    if (demo && !virtual.running) {
      virtual.start();
      virtual.setAlarms(device.alarms);
      if (_water != null) virtual.setWater(_water!);
      if (_meals != null) virtual.setMeals(_meals!);
      syncNeeds();
    } else if (!demo && virtual.running) {
      virtual.stop();
    }
    if (!demo && device.deviceMac.isNotEmpty) ble.keep(device.deviceMac);
    notifyListeners();
  }

  void _bleChanged() {
    if (ble.isConnected && !_wasConnected) _sync();
    _wasConnected = ble.isConnected;
    notifyListeners();
  }

  Future<void> _sync() async {
    await syncAlarms();
    if (_water != null && isConnected) await ble.sendWater(_water!);
    if (_meals != null && isConnected) await ble.sendWater(_meals!);
    syncNeeds();
    syncLanguage();
  }

  Future<void> startDemo() async {
    if (device.name == 'BOTJAH') await device.setName('Miko');
    await device.setDeviceMac(BotjahDevice.demoMac);
  }

  Future<void> forgetDevice() async {
    if (!demo) ble.disconnect();
    _dropNet();
    await device.setDeviceMac('');
  }

  /// Telinga/ekor alat sudah diganti: simpan bentuk sekarang ke alatnya.
  Future<bool> saveLook() async {
    if (demo || !await ble.sendLook(device.look.bytes)) return false;
    await device.markReal();
    return true;
  }

  /// Wajah BOTJAH selama chat AI: berpikir, bicara (makin panjang jawabannya makin lama), atau bingung.
  void aiFace(int step, [String answer = '', MoodType mood = MoodType.happy]) {
    final s = (answer.length / 25).ceil().clamp(2, 8);
    demo ? virtual.ai(step, s, mood) : ble.sendAi(step, s, mood.index);
  }

  void pet() => demo ? virtual.pet() : ble.sendCoupleAction(4);

  /// 0 peluk, 1 cubit, 2 kangen.
  void coupleAction(int type, String from) => demo ? virtual.coupleAction(type, from) : ble.sendCoupleAction(type, from);

  /// Firmware sebelum 4.4 menulis semua pelukan sebagai "Dari Pasangan".
  bool get namesSender => demo || (device.info != null && !Updates.newer('4.4', device.info!.firmware));
  void notifyMessage(String title, String message) =>
      demo ? virtual.notifyMessage(title, message) : ble.sendNotification(title, message, long: _fw('4.9'));

  /// Suara teman yang sedang ditawarkan di layar BOTJAH, selama [offer] sama dengan VOICE_ASK_MS di firmware.
  static const offer = Duration(seconds: 60);
  final _friends = <VoiceClip>[];
  DateTime? _friendsAt;

  /// Ada suara dari teman. Tidak langsung dibunyikan: diputar sesudah telinga kanan BOTJAH diketuk (firmware 5.0).
  void voiceArrived(String from, VoiceClip clip) {
    final now = DateTime.now();
    if (_friendsAt == null || now.difference(_friendsAt!) > offer) _friends.clear();
    _friendsAt = now;
    if (_friends.length == 5) _friends.removeAt(0);
    _friends.add(clip);
    demo ? virtual.walkieIncoming(from) : ble.sendWalkieCommand(0, _fw('5.0') ? from : '');
  }

  void _playFriends() {
    if (_friends.isEmpty) return;
    final c = VoiceClip.loud(_friends);
    _friends.clear();
    talk(c);
  }

  /// Putar rekaman di speaker alat.
  bool get canPlayOnDevice => !demo && isConnected;
  Future<void> playOnDevice(VoiceClip c) => talk(VoiceClip.loud([c]));

  Future<void> syncAlarms() async {
    if (demo) return virtual.setAlarms(device.alarms);
    if (isConnected) await ble.syncAlarms(device.alarmPayloads());
  }

  /// Nilai di alat asli belum bisa dibaca; yang diingat adalah kiriman terakhir dari sini.
  int _brightness = 100, _volume = 60;
  int get brightness => demo ? virtual.brightness : _brightness;
  int get volume => demo ? virtual.volume : _volume;

  void setLevels({int? brightness, int? volume}) {
    _brightness = brightness ?? _brightness;
    _volume = volume ?? _volume;
    if (demo) return virtual.setLevels(brightness: brightness, volume: volume);
    ble.sendSettings(brightness: brightness, volume: volume);
  }

  @override
  void dispose() {
    _disposed = true;
    stopTalking();
    net?.dispose();
    ble.removeListener(_bleChanged);
    device.removeListener(_apply);
    virtual.removeListener(notifyListeners);
    virtual.dispose();
    _voice.dispose();
    super.dispose();
  }
}
