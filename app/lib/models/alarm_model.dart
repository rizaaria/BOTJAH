import '../lang.dart';
class AlarmModel {
  final int slot;        // 0-4
  final int hour;
  final int minute;
  final int daysMask;   // bitmask: bit0=Sun, bit1=Mon ... bit6=Sat
  final int tone;       // 0-2
  final bool enabled;

  const AlarmModel({
    required this.slot,
    required this.hour,
    required this.minute,
    required this.daysMask,
    required this.tone,
    required this.enabled,
  });

  factory AlarmModel.fromList(List<int> v) => AlarmModel(
      slot: v[0], hour: v[1], minute: v[2], daysMask: v[3], tone: v[4], enabled: v[5] == 1);

  AlarmModel copyWith({
    int? slot, int? hour, int? minute, int? daysMask, int? tone, bool? enabled,
  }) => AlarmModel(
    slot: slot ?? this.slot,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    daysMask: daysMask ?? this.daysMask,
    tone: tone ?? this.tone,
    enabled: enabled ?? this.enabled,
  );

  List<int> toBlePaylad() => [slot, hour, minute, daysMask, tone, enabled ? 1 : 0];

  String get timeLabel {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get daysLabel {
    final names = shortDays;
    final days = <String>[];
    for (int i = 0; i < 7; i++) {
      if (daysMask & (1 << i) != 0) days.add(names[i]);
    }
    if (days.length == 7) return tr('Setiap hari', 'Every day');
    if (days.isEmpty) return tr('Tidak ada hari', 'No days');
    return days.join(', ');
  }
}
