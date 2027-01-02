import 'dart:async';
import 'package:flutter/foundation.dart';
import '../lang.dart';
import '../models/alarm_model.dart';
import '../models/botjah_device.dart';
import 'ble_types.dart';
import 'lcd_text.dart';
import 'voice_clip.dart';

enum LcdScreen { face, clock, alarms, status, menu, ringing }

enum Ear { left, right, both }

class LcdPopup {
  final String title;
  final String message;
  const LcdPopup(this.title, this.message);
}

/// BOTJAH tiruan: aturannya mengikuti firmware (onEarEvent dan callback BLE di
/// main.cpp) supaya seluruh aplikasi bisa dicoba tanpa alat.
class VirtualBotjah extends ChangeNotifier {
  VirtualBotjah({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    now = _lastActivity = _clock();
  }

  static List<String> get menuItems => [tr('Kecerahan', 'Brightness'), tr('Volume', 'Volume'), tr('Koneksi', 'Connection'), tr('Lupakan HP', 'Forget phone'), tr('Senyap', 'Mute'), tr('Tentang', 'About')];
  static const _scroll = [LcdScreen.face, LcdScreen.clock, LcdScreen.alarms, LcdScreen.status];

  // Dipercepat dibanding alat asli (30 menit / 1 jam) agar mudah dilihat.
  static const sleepyAfter = Duration(seconds: 60);
  static const sleepAfter = Duration(seconds: 120);

  final DateTime Function() _clock;
  void Function(DeviceStatus)? onStatusUpdate;
  void Function(List<int>)? onDeviceEvent;
  void Function(List<int>)? onVoiceData;

  Timer? _timer;
  bool get running => _timer != null;

  double _battery = 82;
  int get battery => _battery.round();
  bool charging = false;
  int brightness = 100;
  int volume = 60;
  bool muted = false;
  bool bluetooth = true; // false = Wi-Fi; hanya satu yang menyala
  String _wifiName = '';
  int phones = 1; // HP terdaftar
  bool asking = false; // "Lupakan HP" butuh dua kali pilih

  LcdScreen screen = LcdScreen.face;
  int menuIndex = 0;
  LcdPopup? popup;
  DateTime? _popupUntil, _popupAt;
  List<String> popupPages = const [];
  int popupPage = 0;

  MoodType _base = MoodType.idle;
  MoodType? _forced;
  DateTime? _forcedUntil;
  (MoodType, Duration)? _next; // ekspresi lanjutan
  MoodType get mood => _forced ?? _base;

  List<AlarmModel> alarms = const [];
  AlarmModel? ringing;
  String? _lastRing, _lastRemind;
  List<int> _water = const [], _meals = const [];
  DateTime? _hungryAt, _thirstyAt;

  late DateTime now;
  late DateTime _lastActivity;

  void start() {
    if (running) return;
    now = _lastActivity = _clock();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    _changed();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    ringing = null;
    popup = null;
    screen = LcdScreen.face;
    _forced = _next = null;
    _base = MoodType.idle;
  }

  /// Satu detik waktu alat.
  void tick() {
    now = _clock();
    _battery = (_battery + (charging ? .5 : -.01)).clamp(0, 100);
    if (_popupUntil != null && !now.isBefore(_popupUntil!)) _closePopup();
    if (popup != null) popupPage = (now.difference(_popupAt!).inMilliseconds ~/ _pageMs) % popupPages.length;
    if (_forcedUntil != null && !now.isBefore(_forcedUntil!)) {
      final n = _next;
      _forced = _forcedUntil = _next = null;
      if (n != null) force(n.$1, n.$2);
    }

    final idle = now.difference(_lastActivity);
    if (idle >= sleepAfter) {
      _base = MoodType.sleeping;
      screen = LcdScreen.face;
    } else if (idle >= sleepyAfter) {
      _base = MoodType.sleepy;
    } else if (battery < 15 && !charging) {
      _base = MoodType.hungry;
    } else {
      _base = _wanting ?? MoodType.idle;
    }
    _checkAlarms();
    _checkReminders();
    final now_ = (screen, mood, popup, popupPage, ringing, battery, charging, now.hour * 60 + now.minute);
    if (now_ == _shown) return;
    _changed();
  }

  void _checkAlarms() {
    final key = '${now.year}-${now.month}-${now.day} ${now.hour}:${now.minute}';
    if (ringing != null || _lastRing == key) return;
    for (final a in alarms) {
      if (a.enabled && a.hour == now.hour && a.minute == now.minute && a.daysMask & (1 << (now.weekday % 7)) != 0) {
        _lastRing = key;
        ringing = a;
        screen = LcdScreen.ringing;
        _lastActivity = now;
        return;
      }
    }
  }

  /// Lapar dan haus bergantian bila dua-duanya, sama dengan wanting() di firmware.
  MoodType? get _wanting {
    final h = _hungryAt != null && !now.isBefore(_hungryAt!), t = _thirstyAt != null && !now.isBefore(_thirstyAt!);
    return h && (!t || now.second ~/ 10 % 2 == 0) ? MoodType.hungry : t ? MoodType.thirsty : null;
  }

  /// Menit dari sekarang sampai lapar dan haus. null: tidak pernah.
  void setNeeds(int? hungry, int? thirsty) {
    DateTime? at(int? m) => m == null ? null : _clock().add(Duration(minutes: m));
    _hungryAt = at(hungry);
    _thirstyAt = at(thirsty);
  }

  /// Pengingat makan dan minum, aturannya sama dengan DailyReminder di firmware.
  void _checkReminders() {
    final key = '${now.day} ${now.hour}:${now.minute}';
    if (_lastRemind == key || ringing != null) return;
    _lastRemind = key;
    bool due(List<int> w, int goal) {
      if (w.length < 4 || w[1] == 0 || w[2] >= goal) return false;
      for (var i = 4; i + 1 < w.length; i += 2) {
        if (w[i] == now.hour && w[i + 1] == now.minute) return true;
      }
      return false;
    }

    if (due(_meals, 3)) return notifyMessage(tr('Waktunya makan', 'Time to eat'), _meals[2] == 0 ? tr('Yuk, makan dulu!', 'Let\'s eat!') : tr('Kamu sudah makan ${_meals[2]} dari 3 kali', 'You had ${_meals[2]} of 3 meals'));
    if (due(_water, 8)) notifyMessage(tr('Waktunya minum', 'Time to drink'), _water[2] == 0 ? tr('Yuk, gelas pertamamu!', 'Your first glass!') : tr('Kamu sudah ${_water[2]} dari 8 gelas', 'You had ${_water[2]} of 8 glasses'));
  }

  // ── Sentuhan telinga ────────────────────────────────────────
  void tapEar(Ear ear) {
    if (_wakeOrDismiss(ear)) return;
    if (screen == LcdScreen.menu) {
      if (ear != Ear.both) asking = false;
      switch (ear) {
        case Ear.right:
          menuIndex = (menuIndex + 1) % menuItems.length;
        case Ear.left:
          menuIndex = (menuIndex - 1 + menuItems.length) % menuItems.length;
        case Ear.both:
          _runMenu();
      }
    } else if (ear == Ear.both) {
      screen = LcdScreen.menu;
      menuIndex = 0;
      asking = false;
    } else {
      final i = _scroll.indexOf(screen) + (ear == Ear.right ? 1 : -1);
      screen = _scroll[i.clamp(0, _scroll.length - 1)];
    }
    _changed();
  }

  void vowDone(String name) {
    _touch();
    _show(name, tr('Resmi jadi pasanganmu!', 'is now your partner!'));
    force(MoodType.love, const Duration(seconds: 8));
    _next = (MoodType.veryHappy, const Duration(seconds: 3));
  }

  // ── Wi-Fi tiruan, supaya halamannya bisa dicoba tanpa alat ──
  void Function(WifiInfo?, List<WifiNet>?, bool done)? onWifi;
  void _wifi(WifiState s, String name) => onWifi?.call(WifiInfo(s, name.isEmpty ? 0 : 1, -52, List.filled(32, 0), name), null, false);
  void scanWifi() => Timer(const Duration(seconds: 1), () => onWifi?.call(null, [WifiNet(tr('Wi-Fi contoh', 'Sample Wi-Fi'), -48, true), WifiNet(tr('Warung sebelah', 'Cafe next door'), -71, false)], true));
  bool joinWifi(String name) {
    _wifiName = name;
    useRadio(wifi: true);
    return true;
  }

  bool forgetWifi() {
    _wifiName = '';
    _wifi(WifiState.none, '');
    return true;
  }

  void useRadio({required bool wifi}) {
    bluetooth = !wifi;
    _wifi(wifi ? WifiState.searching : WifiState.standby, _wifiName);
    if (wifi) {
      Timer(const Duration(seconds: 2), () {
        if (!bluetooth) _wifi(WifiState.online, _wifiName);
      });
    }
    _changed();
  }

  void holdEar(Ear ear) {
    // Ada pesan di layar: tutup, lalu langsung balas
    if (ringing == null && mood != MoodType.sleeping && popup != null) _closePopup();
    if (_wakeOrDismiss(ear)) return;
    switch (ear) {
      case Ear.right:
        onDeviceEvent?.call(const [evVoiceStart]);
        force(MoodType.listening, const Duration(seconds: 30));
      case Ear.left:
        onDeviceEvent?.call(const [0]);
        force(MoodType.love, const Duration(seconds: 3));
      case Ear.both:
        screen = LcdScreen.face;
    }
    _changed();
  }

  void releaseEar(Ear ear) {
    if (ear != Ear.right || _forced != MoodType.listening) return;
    // Tidak ada mic di sini: kirim contoh suara dalam potongan 20 ms seperti alat asli
    final pcm = VoiceClip.meow().pcm, n = pcm.length;
    for (var i = 0; i < n; i += 160) {
      onVoiceData?.call(pcm.sublist(i, i + 160 > n ? n : i + 160));
    }
    onDeviceEvent?.call([evVoiceEnd, n & 255, n >> 8 & 255, n >> 16]);
    force(MoodType.happy, const Duration(seconds: 2));
  }

  bool _wakeOrDismiss(Ear ear) {
    final asleep = mood == MoodType.sleeping;
    _touch();
    if (asleep) {
      force(MoodType.surprised, const Duration(seconds: 2));
      return true;
    }
    if (ringing != null) {
      ringing = null;
      screen = LcdScreen.face;
      force(MoodType.happy, const Duration(seconds: 2));
      return true;
    }
    if (popup != null) {
      if (_voiceOffered && ear == Ear.right) {
        _closePopup();
        onDeviceEvent?.call(const [evListen]);
        force(MoodType.talking, const Duration(seconds: 3));
        return true;
      }
      if (ear == Ear.right && popupPage < popupPages.length - 1) {
        // Halaman berikutnya, seperti di alat
        popupPage++;
        _popupAt = now.subtract(Duration(milliseconds: popupPage * _pageMs));
        _popupUntil = _popupAt!.add(_popupTime);
        _changed();
        return true;
      }
      _closePopup();
      _changed();
      return true;
    }
    return false;
  }

  void _runMenu() {
    switch (menuIndex) {
      case 0:
        brightness = brightness >= 100 ? 25 : 100;
      case 1:
        volume = volume >= 100 ? 20 : volume + 20;
      case 2:
        if (_wifiName.isEmpty) {
          screen = LcdScreen.face;
          _show(tr('Belum ada Wi-Fi', 'No Wi-Fi yet'), tr('Daftarkan dari aplikasi', 'Add it from the app'));
        } else {
          useRadio(wifi: bluetooth);
        }
      case 3:
        if (phones == 0) return;
        if (asking) phones = 0;
        asking = !asking;
      case 4:
        muted = !muted;
      case 5:
        screen = LcdScreen.status;
    }
  }

  // ── Gerakan & belaian ───────────────────────────────────────
  void shake() {
    _touch();
    force(MoodType.dizzy, const Duration(seconds: 3));
  }

  void pet() {
    _touch();
    force(MoodType.shy, const Duration(seconds: 3));
  }

  void setCharging(bool v) {
    charging = v;
    _touch();
    force(v ? MoodType.veryHappy : MoodType.idle, const Duration(seconds: 2));
  }

  void setBattery(double v) {
    _battery = v.clamp(0, 100);
    _changed();
  }

  // ── Perintah dari aplikasi (setara karakteristik BLE) ───────
  void notifyMessage(String title, String message) {
    _touch();
    _show(title, message);
    force(MoodType.veryHappy, const Duration(seconds: 5));
  }

  void setWater(List<int> payload) => _water = payload;
  void setMeals(List<int> payload) => _meals = payload;

  /// Chat AI, aturannya sama dengan onAi di firmware.
  void ai(int step, int seconds, [MoodType after = MoodType.happy]) {
    if (ringing != null || screen == LcdScreen.menu || _forced == MoodType.listening) return;
    _touch();
    switch (step) {
      case aiThinking:
        force(MoodType.thinking, const Duration(seconds: 125));
      case aiAnswer:
        force(MoodType.talking, Duration(seconds: seconds));
        _next = (after, const Duration(milliseconds: 2500));
      default:
        force(MoodType.confused, const Duration(seconds: 3));
    }
  }

  void drink() => _consume(MoodType.drinking);
  void eat() => _consume(MoodType.eating);

  void _consume(MoodType m) {
    _touch();
    _closePopup();
    force(m, const Duration(milliseconds: 3500));
    _next = (MoodType.happy, const Duration(seconds: 2));
  }

  void coupleAction(int type, String from) {
    _touch();
    final did = [tr('memelukmu', 'hugged you'), tr('mencubitmu', 'pinched you'), tr('kangen kamu', 'misses you')];
    if (type < 0 || type >= did.length) return;
    _show(from, did[type]);
    final (first, ms, then) = const [(MoodType.love, 5000, null), (MoodType.surprised, 800, MoodType.shy), (MoodType.shy, 1800, MoodType.love)][type];
    force(first, Duration(milliseconds: ms));
    if (then != null) _next = (then, Duration(milliseconds: 5000 - ms));
  }

  void walkieIncoming(String from) {
    _touch();
    _show(from, tr('mengirim suara. Ketuk telinga kanan', 'sent a voice. Tap the right ear'));
    _popupUntil = _popupAt!.add(const Duration(seconds: 60));
    _voiceOffered = true;
    force(MoodType.walkieRecv, const Duration(seconds: 5));
  }

  void setAlarms(List<AlarmModel> list) {
    alarms = List.unmodifiable(list);
    _changed();
  }

  void setLevels({int? brightness, int? volume}) {
    this.brightness = brightness ?? this.brightness;
    this.volume = volume ?? this.volume;
    _changed();
  }

  void force(MoodType m, Duration d) {
    _forced = m;
    _next = null;
    _forcedUntil = _clock().add(d);
    screen = screen == LcdScreen.ringing ? screen : (m == MoodType.happy ? screen : LcdScreen.face);
    _changed();
  }

  void _show(String title, String message) {
    _voiceOffered = false;
    popup = LcdPopup(title, message);
    popupPages = lcdPages(message);
    popupPage = 0;
    _popupAt = _clock();
    _popupUntil = _popupAt!.add(_popupTime);
  }

  static const _pageMs = 2500;
  Duration get _popupTime => Duration(milliseconds: popupPages.length > 2 ? popupPages.length * _pageMs : 5000);

  bool _voiceOffered = false; // suara teman menunggu didengar
  void _closePopup() {
    popup = _popupUntil = null;
    _voiceOffered = false;
  }

  void _touch() {
    _lastActivity = _clock();
    _base = MoodType.idle;
  }

  Object? _shown; // yang terakhir terlihat di layar
  void _changed() {
    _shown = (screen, mood, popup, popupPage, ringing, battery, charging, now.hour * 60 + now.minute);
    onStatusUpdate?.call(DeviceStatus(batteryPercent: battery, mood: mood.index));
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
