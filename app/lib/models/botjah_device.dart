import '../services/aman.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/ble_types.dart';
import 'aksesori.dart';
import 'alarm_model.dart';
import 'dart:convert';
import '../lang.dart';

enum MoodType {
  idle, happy, veryHappy, sad, angry, annoyed, dizzy,
  confused, sleepy, sleeping, love, walkieRecv, listening, talking,
  // indeks 14+ hanya ada di firmware V4 (ESP32-C3)
  wink, shy, surprised, hungry, drinking,
  thinking, // firmware 4.6
  eating, thirsty // firmware 4.7
}

/// Warna, telinga, dan ekor. Urutannya sama dengan LookColor/LookEars/LookTail di firmware.
@immutable
class Look {
  const Look(this.color, this.ears, this.tail);
  final String color, ears, tail;

  static Look? parse(List<int> d) {
    final c = BotjahDevice.bodyColors, e = BotjahDevice.earNames.keys.toList(), t = BotjahDevice.tailNames.keys.toList();
    if (d.length < 4 || d[0] != 1 || d.any((x) => x < 0) || d[1] >= c.length || d[2] >= e.length || d[3] >= t.length) return null;
    return Look(c[d[1]], e[d[2]], t[d[3]]);
  }

  List<int> get bytes => [1, BotjahDevice.bodyColors.indexOf(color), BotjahDevice.earNames.keys.toList().indexOf(ears), BotjahDevice.tailNames.keys.toList().indexOf(tail)];
  String get label => tr('warna $color, telinga ${BotjahDevice.earNames[ears]!.toLowerCase()}, ${tail.isEmpty ? 'tanpa ekor' : 'ekor ${BotjahDevice.tailNames[tail]!.toLowerCase()}'}', '${BotjahDevice.colorName(color)} body, ${BotjahDevice.earNames[ears]!.toLowerCase()} ears, ${tail.isEmpty ? 'no tail' : '${BotjahDevice.tailNames[tail]!.toLowerCase()} tail'}');

  @override
  bool operator ==(Object o) => o is Look && o.color == color && o.ears == ears && o.tail == tail;
  @override
  int get hashCode => Object.hash(color, ears, tail);
}

/// Kode alat (MAC ESP32) dan versi firmware, dibaca lewat Bluetooth.
@immutable
class DeviceInfo {
  const DeviceInfo(this.bytes);
  final List<int> bytes; // [1, MAC 6 byte, mayor, minor]

  static DeviceInfo? parse(List<int> d) =>
      d.length < 9 || d[0] != 1 || d.any((x) => x < 0 || x > 255) ? null : DeviceInfo(List.unmodifiable(d.take(9)));

  String get code {
    final h = [for (final x in bytes.sublist(1, 7)) x.toRadixString(16).padLeft(2, '0')].join().toUpperCase();
    return '${h.substring(0, 4)}-${h.substring(4, 8)}-${h.substring(8)}';
  }

  String get firmware => '${bytes[7]}.${bytes[8]}';
}

class BotjahDevice extends ChangeNotifier with Aman {
  static const demoMac = 'DEMO';
  static const bodyColors = ['krem', 'oren', 'abu', 'hitam', 'putih'];
  static String colorName(String c) => Lang.en ? const {'krem': 'Cream', 'oren': 'Orange', 'abu': 'Gray', 'hitam': 'Black', 'putih': 'White'}[c] ?? c : c;
  static const maxAlarms = 5;
  static Map<String, String> get earNames => {'klasik': tr('Kucing', 'Cat'), 'mungil': tr('Mungil', 'Tiny'), 'lancip': tr('Lancip', 'Pointy'), 'beruang': tr('Beruang', 'Bear'), 'kelinci': tr('Kelinci', 'Bunny')};
  static Map<String, String> get tailNames => {'kucing': tr('Kucing', 'Cat'), 'beruang': tr('Beruang', 'Bear'), 'kelinci': tr('Kelinci', 'Bunny'), '': tr('Tanpa ekor', 'No tail')};

  // Device info
  String _name = 'BOTJAH';
  String _deviceMac = '';
  int _batteryPercent = 50;
  MoodType _mood = MoodType.idle;
  String _bodyColor = 'hitam'; // sama dengan bawaan firmware (include/config.h)
  List<AlarmModel> _alarms = const [
    AlarmModel(slot: 0, hour: 6, minute: 30, daysMask: 62, tone: 0, enabled: true),
  ];

  // Tampilan di aplikasi, samakan dengan hasil cetak
  String ears = 'klasik';
  String tail = 'kucing';
  String scene = 'langit'; // Backdrop.id
  bool faceOnly = false;
  String hat = '', outfit = ''; // Aksesori.id, kosong: tidak dipakai

  /// Bentuk alat aslinya, dibaca lewat Bluetooth. null: belum pernah terhubung.
  Look? real;
  DeviceInfo? info;

  Future<void> setInfo(DeviceInfo? i) async {
    if (listEquals(i?.bytes, info?.bytes)) return;
    info = i;
    notifyListeners();
    await _save();
  }

  Look get look => Look(_bodyColor, ears, tail);
  bool get experimenting => real != null && real != look;

  /// Alat baru, atau bentuknya diubah di alat: tampilan ikut. Kalau sama, percobaan pengguna dibiarkan.
  Future<void> adopt(Look l) async {
    if (l == real) return;
    real = l;
    await backToReal();
  }

  Future<void> backToReal() async {
    final r = real;
    if (r == null) return;
    _bodyColor = r.color;
    ears = r.ears;
    tail = r.tail;
    notifyListeners();
    await _save();
  }

  Future<void> markReal() async {
    real = look;
    notifyListeners();
    await _save();
  }

  String get name => _name;
  String get deviceMac => _deviceMac;
  bool get isDemo => _deviceMac == demoMac;
  String get bodyColor => _bodyColor;
  List<AlarmModel> get alarms => List.unmodifiable(_alarms);

  /// Selalu 5 slot, supaya alarm yang dihapus ikut mati di alat.
  List<List<int>> alarmPayloads() => [
        for (int i = 0; i < maxAlarms; i++)
          i < _alarms.length ? _alarms[i].copyWith(slot: i).toBlePaylad() : [i, 0, 0, 0, 0, 0],
      ];
  int get batteryPercent => _batteryPercent;
  MoodType get mood => _mood;
  String get moodLabel => moodName(_mood);

  static String moodName(MoodType m) {
    switch (m) {
      case MoodType.happy:      return tr('Senang', 'Happy');
      case MoodType.veryHappy:  return tr('Sangat Senang', 'Very happy');
      case MoodType.sad:        return tr('Sedih', 'Sad');
      case MoodType.angry:      return tr('Marah', 'Angry');
      case MoodType.annoyed:    return tr('Kesal', 'Annoyed');
      case MoodType.dizzy:      return tr('Pusing', 'Dizzy');
      case MoodType.confused:   return tr('Bingung', 'Confused');
      case MoodType.sleepy:     return tr('Ngantuk', 'Sleepy');
      case MoodType.sleeping:   return tr('Tidur', 'Asleep');
      case MoodType.love:       return tr('Sayang', 'Loving');
      case MoodType.listening:  return tr('Mendengar', 'Listening');
      case MoodType.talking:    return tr('Berbicara', 'Talking');
      case MoodType.walkieRecv: return tr('Ada pesan', 'Got a message');
      case MoodType.wink:       return tr('Genit', 'Cheeky');
      case MoodType.shy:        return tr('Malu-malu', 'Shy');
      case MoodType.surprised:  return tr('Kaget', 'Surprised');
      case MoodType.hungry:     return tr('Lapar', 'Hungry');
      case MoodType.drinking:   return tr('Minum', 'Drinking');
      case MoodType.thinking:   return tr('Mikir', 'Thinking');
      case MoodType.eating:     return tr('Makan', 'Eating');
      case MoodType.thirsty:    return tr('Haus', 'Thirsty');
      default:                  return tr('Santai', 'Relaxed');
    }
  }

  void updateFromStatus(DeviceStatus status) {
    final mood = MoodType.values[status.mood.clamp(0, MoodType.values.length - 1)];
    if (mood == _mood && status.batteryPercent == _batteryPercent) return;
    _batteryPercent = status.batteryPercent;
    _mood = mood;
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _name = prefs.getString('botjah_name') ?? 'BOTJAH';
    _deviceMac = prefs.getString('device_mac') ?? '';
    ears = earNames.containsKey(prefs.getString('ears')) ? prefs.getString('ears')! : 'klasik';
    tail = tailNames.containsKey(prefs.getString('tail')) ? prefs.getString('tail')! : 'kucing';
    // Sebelum 1.1.0 disimpan sebagai nomor urut
    scene = prefs.getString('latar') ?? const ['langit', 'lemon', 'daun', 'sakura', 'laut', 'senja', 'malam', 'aurora'].elementAtOrNull(prefs.getInt('scene') ?? 0) ?? 'langit';
    faceOnly = prefs.getBool('face_only') ?? false;
    hat = Aksesori.isHat(prefs.getString('hiasan')) ? prefs.getString('hiasan')! : '';
    outfit = Aksesori.isOutfit(prefs.getString('baju')) ? prefs.getString('baju')! : '';
    _bodyColor = prefs.getString('body_color') ?? 'hitam';
    if (!bodyColors.contains(_bodyColor)) _bodyColor = 'hitam';
    real = Look.parse([for (final x in prefs.getStringList('real_look') ?? const <String>[]) int.tryParse(x) ?? -1]);
    info = DeviceInfo.parse([for (final x in prefs.getStringList('device_info') ?? const <String>[]) int.tryParse(x) ?? -1]);
    final saved = prefs.getString('alarms');
    if (saved != null) {
      _alarms = [for (final a in jsonDecode(saved) as List) AlarmModel.fromList(List<int>.from(a as List))];
    }
    notifyListeners();
  }

  Future<void> setName(String name) async {
    _name = name;
    notifyListeners();
    await _save();
  }

  Future<void> setDeviceMac(String mac) async {
    _deviceMac = mac;
    if (mac.isEmpty || mac == demoMac) real = info = null; // alat dilepas
    notifyListeners();
    await _save();
  }

  Future<void> setBodyColor(String c) async {
    _bodyColor = c;
    notifyListeners();
    await _save();
  }

  Future<void> setAlarms(List<AlarmModel> list) async {
    _alarms = list.take(maxAlarms).toList();
    notifyListeners();
    await _save();
  }

  Future<void> setLook({String? ears, String? tail, String? scene, bool? faceOnly, String? hat, String? outfit}) async {
    this.ears = ears ?? this.ears;
    this.tail = tail ?? this.tail;
    this.scene = scene ?? this.scene;
    this.faceOnly = faceOnly ?? this.faceOnly;
    this.hat = hat ?? this.hat;
    this.outfit = outfit ?? this.outfit;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('botjah_name', _name);
    await prefs.setString('device_mac', _deviceMac);
    await prefs.setString('body_color', _bodyColor);
    await prefs.setString('alarms', jsonEncode([for (final a in _alarms) a.toBlePaylad()]));
    await prefs.setString('ears', ears);
    await prefs.setString('tail', tail);
    await prefs.setString('latar', scene);
    await prefs.setBool('face_only', faceOnly);
    await prefs.setString('hiasan', hat);
    await prefs.setString('baju', outfit);
    real == null ? await prefs.remove('real_look') : await prefs.setStringList('real_look', [for (final b in real!.bytes) '$b']);
    info == null ? await prefs.remove('device_info') : await prefs.setStringList('device_info', [for (final b in info!.bytes) '$b']);
  }
}
