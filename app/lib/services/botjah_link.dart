import 'package:flutter/foundation.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import 'ble_service.dart';
import 'inbox.dart';
import 'updates.dart';
import 'virtual_botjah.dart';
import 'voice_clip.dart';

/// Satu pintu untuk semua layar: perintah diteruskan ke BOTJAH virtual (mode
/// tanpa alat) atau ke alat asli lewat BLE.
class BotjahLink extends ChangeNotifier {
  final BleService ble;
  final BotjahDevice device;
  final VirtualBotjah virtual;
  final Inbox inbox;
  late final VoiceReceiver _voice = VoiceReceiver(onClip: (c) => inbox.add(InboxItem.voice(c, sample: demo)));

  BotjahLink({required this.ble, required this.device, VirtualBotjah? virtual, Inbox? inbox})
      : virtual = virtual ?? VirtualBotjah(),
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
    if (ble.isConnected) ble.sendWater(payload);
  }

  void setMeals(List<int> payload) {
    _meals = payload;
    if (demo) return virtual.setMeals(payload);
    if (ble.isConnected) ble.sendWater(payload);
  }

  /// Kapan BOTJAH mulai terlihat lapar atau haus.
  void syncNeeds() {
    final n = needs?.call();
    if (n == null) return;
    if (demo) return virtual.setNeeds(n.$1, n.$2);
    if (ble.isConnected) ble.sendNeeds(n.$1, n.$2);
  }

  /// Bahasa tulisan di layar alat.
  void syncLanguage() {
    if (!demo && ble.isConnected) ble.sendLanguage(Lang.en);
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
        _voice.start();
      case evVoiceEnd:
        _voice.end(d.length >= 4 ? d[1] | d[2] << 8 | d[3] << 16 : null);
    }
  }

  bool get demo => device.isDemo;
  bool get isConnected => demo || ble.isConnected;
  bool _wasConnected = false;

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
    if (_water != null && ble.isConnected) await ble.sendWater(_water!);
    if (_meals != null && ble.isConnected) await ble.sendWater(_meals!);
    syncNeeds();
    syncLanguage();
  }

  Future<void> startDemo() async {
    if (device.name == 'BOTJAH') await device.setName('Miko');
    await device.setDeviceMac(BotjahDevice.demoMac);
  }

  Future<void> forgetDevice() async {
    if (!demo) ble.disconnect();
    await device.setDeviceMac('');
  }

  /// Telinga/ekor alat sudah diganti: simpan bentuk sekarang ke alatnya.
  Future<bool> saveLook() async {
    if (demo || !await ble.sendLook(device.look.bytes)) return false;
    await device.markReal();
    return true;
  }

  /// Wajah BOTJAH selama chat AI: berpikir, bicara (makin panjang jawabannya makin lama), atau bingung.
  void aiFace(int step, [String answer = '']) {
    final s = (answer.length / 25).ceil().clamp(2, 8);
    demo ? virtual.ai(step, s) : ble.sendAi(step, s);
  }

  void pet() => demo ? virtual.pet() : ble.sendCoupleAction(4);

  /// 0 peluk, 1 cubit, 2 kangen.
  void coupleAction(int type, String from) => demo ? virtual.coupleAction(type, from) : ble.sendCoupleAction(type, from);

  /// Firmware sebelum 4.4 menulis semua pelukan sebagai "Dari Pasangan".
  bool get namesSender => demo || (device.info != null && !Updates.newer('4.4', device.info!.firmware));
  void notifyMessage(String title, String message) =>
      demo ? virtual.notifyMessage(title, message) : ble.sendNotification(title, message);

  /// Ada suara dari teman: BOTJAH memberi tahu, suaranya diputar di aplikasi.
  void voiceArrived(String from) => demo ? virtual.walkieIncoming(from) : ble.sendWalkieCommand(0);

  Future<void> syncAlarms() async {
    if (demo) return virtual.setAlarms(device.alarms);
    if (ble.isConnected) await ble.syncAlarms(device.alarmPayloads());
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
    ble.removeListener(_bleChanged);
    device.removeListener(_apply);
    virtual.removeListener(notifyListeners);
    virtual.dispose();
    _voice.dispose();
    super.dispose();
  }
}
