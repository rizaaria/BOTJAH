import 'package:flutter/material.dart';
import '../services/virtual_botjah.dart';
import 'cat_face.dart';
import '../lang.dart';

/// Isi layar LCD bulat 240x240 milik BOTJAH virtual.
class BotjahLcd extends StatelessWidget {
  final VirtualBotjah virtual;
  final double size;
  const BotjahLcd({super.key, required this.virtual, required this.size});

  static String two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final v = virtual;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(
          child: SizedBox.square(
            dimension: 240,
            child: Opacity(
              opacity: .35 + .65 * v.brightness / 100,
              child: Stack(children: [
                Positioned.fill(
                  child: DefaultTextStyle(
                    style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.2, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                    child: v.screen == LcdScreen.face
                        ? CatFace(mood: v.mood, size: 240)
                        : ColoredBox(color: Colors.black, child: Center(child: _content(v))),
                  ),
                ),
                if (v.popup != null) _popup(v.popup!, v),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _popup(LcdPopup p, VirtualBotjah v) => Positioned(
        left: 34,
        right: 34,
        bottom: 26,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFFF8FB0), borderRadius: BorderRadius.circular(18)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF3A0E1E), fontSize: 13, fontWeight: FontWeight.w600)),
            Text(v.popupPages[v.popupPage], maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF3A0E1E), fontSize: 16, fontWeight: FontWeight.w800, height: 1.1)),
            if (v.popupPages.length > 1) Text('${v.popupPage + 1}/${v.popupPages.length}', style: const TextStyle(color: Color(0xFF7A3048), fontSize: 11, height: 1.2)),
          ]),
        ),
      );

  Widget _content(VirtualBotjah v) {
    final n = v.now;
    const small = TextStyle(fontSize: 15, color: Color(0xFFAAB0C0), fontWeight: FontWeight.w500);
    switch (v.screen) {
      case LcdScreen.clock:
        final days = longDays;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(days[n.weekday % 7], style: const TextStyle(color: Color(0xFFFF8FB0), fontSize: 20)),
          Text('${two(n.hour)}:${two(n.minute)}', style: const TextStyle(fontSize: 66, fontWeight: FontWeight.w800, height: 1.1)),
          Text('${n.day}/${n.month}/${n.year}', style: small),
        ]);
      case LcdScreen.alarms:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Alarm', 'Alarm'), style: const TextStyle(color: Color(0xFFFFDD1C), fontSize: 18)),
          const SizedBox(height: 6),
          if (v.alarms.isEmpty) Text(tr('Belum ada', 'None yet'), style: small),
          for (final a in v.alarms.take(4))
            Text(a.timeLabel, style: TextStyle(fontSize: 28, height: 1.25, color: a.enabled ? Colors.white : const Color(0xFF666680))),
        ]);
      case LcdScreen.status:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${v.battery}%', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w800, color: v.battery < 15 ? const Color(0xFFFF2E3A) : const Color(0xFF34D399))),
          Text(v.charging ? tr('Mengisi baterai', 'Charging') : tr('Baterai', 'Battery'), style: small),
          const SizedBox(height: 8),
          Text(v.bluetooth ? tr('Lewat Bluetooth', 'Via Bluetooth') : tr('Lewat Wi-Fi', 'Via Wi-Fi')),
          Text(v.muted ? tr('Senyap', 'Muted') : 'Volume ${v.volume}%'),
        ]);
      case LcdScreen.menu:
        final i = v.menuIndex, m = VirtualBotjah.menuItems;
        final value = ['${v.brightness}%', '${v.volume}%', v.bluetooth ? 'Bluetooth' : 'Wi-Fi', v.asking ? tr('Yakin? Ketuk lagi', 'Sure? Tap again') : tr('${v.phones} terdaftar', '${v.phones} paired'), v.muted ? tr('Ya', 'Yes') : tr('Tidak', 'No'), tr('Buka', 'Open')][i];
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(m[(i - 1 + m.length) % m.length], style: small),
          const SizedBox(height: 10),
          Container(
            width: 176,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFFFDD1C), borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              Text(m[i], style: const TextStyle(color: Color(0xFF1A1500), fontSize: 23, fontWeight: FontWeight.w800)),
              Text(value, style: const TextStyle(color: Color(0xFF4A3E00), fontSize: 16)),
            ]),
          ),
          const SizedBox(height: 10),
          Text(m[(i + 1) % m.length], style: small),
        ]);
      case LcdScreen.ringing:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.alarm_rounded, color: Color(0xFFFF2E3A), size: 52),
          Text(v.ringing?.timeLabel ?? '', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
          Text(tr('Sentuh telinga', 'Touch an ear'), style: small),
        ]);
      case LcdScreen.face:
        return const SizedBox.shrink();
    }
  }
}
