import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/progress.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';

/// Warna, telinga, ekor, dan latar.
void showDress(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _Dress());

/// Pembeda antara percobaan di aplikasi dan bentuk alat aslinya.
class _RealLook extends StatefulWidget {
  final BotjahDevice d;
  const _RealLook(this.d);
  @override
  State<_RealLook> createState() => _RealLookState();
}

class _RealLookState extends State<_RealLook> {
  bool _busy = false;
  String? _note;

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await context.read<BotjahLink>().saveLook();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = ok ? null : 'Belum tersimpan. Dekatkan BOTJAH, sentuh telinganya, lalu coba lagi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    if (!d.experimenting) {
      return const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.check_circle_rounded, size: 18, color: AppColors.ok),
          SizedBox(width: 8),
          Flexible(child: Text('Sama dengan BOTJAH aslimu', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink2))),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: AppColors.sunBg,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Ini percobaan di aplikasi', style: TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('Aslinya ${d.real!.label}. Kalau alatnya sudah kamu ganti, simpan supaya ikut berubah.', style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          if (_note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_note!, style: const TextStyle(fontSize: 13, color: AppColors.pink, fontWeight: FontWeight.w700))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: _busy ? null : d.backToReal, child: const Text('Seperti aslinya')),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Menyimpan...' : 'Simpan ke BOTJAH')),
          ]),
        ]),
      ),
    );
  }
}

class _Dress extends StatelessWidget {
  const _Dress();
  @override
  Widget build(BuildContext context) {
    final d = context.watch<BotjahDevice>(), p = context.watch<Progress>();
    final b = Backdrop.all[d.scene.clamp(0, Backdrop.all.length - 1)];
    void did(void Function() f) {
      f();
      p.record(Act.dress);
    }

    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 8), child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)));
    Widget chips(Map<String, String> m, String now, void Function(String) set) => Wrap(spacing: 8, runSpacing: 0, children: [
          for (final e in m.entries)
            ChoiceChip(
              key: ValueKey('gaya-${e.value}'),
              label: Text(e.value),
              selected: now == e.key,
              onSelected: (_) => did(() => set(e.key)),
              showCheckmark: false,
              labelStyle: TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: now == e.key ? Colors.white : AppColors.ink),
              selectedColor: AppColors.ink,
              backgroundColor: AppColors.card2,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
        ]);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [b.top, b.bottom])),
            padding: const EdgeInsets.all(10),
            child: Center(child: Botjah3D(color: d.bodyColor, ears: d.ears, tail: d.tail, mood: MoodType.happy, size: 210, freeTurn: true, floor: b.floor)),
          ),
          if (d.real != null) _RealLook(d),
          label('Warna badan'),
          Row(children: [
            for (final c in BotjahDevice.bodyColors)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Semantics(
                  button: true,
                  selected: d.bodyColor == c,
                  label: 'Warna $c',
                  child: GestureDetector(
                    key: ValueKey('color-$c'),
                    onTap: () => did(() => d.setBodyColor(c)),
                    child: Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: d.bodyColor == c ? AppColors.ink : Colors.transparent)),
                      child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: skinColor(c), border: Border.all(color: AppColors.line))),
                    ),
                  ),
                ),
              ),
          ]),
          label('Telinga'),
          chips(BotjahDevice.earNames, d.ears, (v) => d.setLook(ears: v)),
          label('Ekor'),
          chips(BotjahDevice.tailNames, d.tail, (v) => d.setLook(tail: v)),
          label('Latar'),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (i, x) in Backdrop.all.indexed)
              Semantics(
                button: true,
                selected: d.scene == i,
                label: p.level >= x.level ? 'Latar ${x.name}' : 'Latar ${x.name}, terbuka di level ${x.level}',
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('latar-$i'),
                  onTap: p.level >= x.level ? () => did(() => d.setLook(scene: i)) : null,
                  child: SizedBox(
                    width: 72,
                    child: Column(children: [
                      Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(width: 3, color: d.scene == i ? AppColors.ink : Colors.transparent),
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [x.top, x.bottom]),
                        ),
                        child: p.level >= x.level ? null : Icon(Icons.lock_rounded, size: 20, color: x.dark ? Colors.white : AppColors.ink),
                      ),
                      const SizedBox(height: 3),
                      Text(p.level >= x.level ? x.name : 'Level ${x.level}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink2)),
                    ]),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
