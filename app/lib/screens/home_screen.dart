import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/progress.dart';
import '../services/virtual_botjah.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/botjah_lcd.dart';
import '../widgets/cat_face.dart';
import '../widgets/inbox_card.dart';
import '../widgets/ui.dart';
import 'ai_chat_screen.dart';
import 'dress_sheet.dart';
import 'play_screens.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _TopRow(),
            SizedBox(height: 12),
            _Stage(),
            SizedBox(height: 12),
            _ChatBar(),
            SizedBox(height: 12),
            _Shortcuts(),
            Heading('Hari ini'),
            _MissionSummary(),
            SizedBox(height: 10),
            _MoodCheck(),
            SizedBox(height: 10),
            _Water(),
            Heading('Dari BOTJAH'),
            InboxCard(),
            _Simulator(),
          ]),
        ),
      );
}

class _TopRow extends StatelessWidget {
  const _TopRow();
  @override
  Widget build(BuildContext context) {
    final d = context.watch<BotjahDevice>(), p = context.watch<Progress>(), l = context.watch<BotjahLink>();
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w900)),
          Text(l.isConnected ? '${d.moodLabel}${l.demo ? ' · virtual' : ''}' : 'Tidak terhubung', style: const TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w700, fontSize: 14)),
        ]),
      ),
      if (p.streak > 0) ...[
        Semantics(label: 'Runtutan ${p.streak} hari', child: Pill('${p.streak}', icon: Icons.local_fire_department_rounded, color: p.streakSafe ? AppColors.amber : AppColors.ink3)),
        const SizedBox(width: 6),
      ],
      if (l.isConnected)
        Semantics(label: 'Baterai ${d.batteryPercent} persen', child: Pill('${d.batteryPercent}%', icon: d.batteryPercent < 15 ? Icons.battery_alert_rounded : Icons.battery_full_rounded, color: d.batteryPercent < 15 ? AppColors.pink : AppColors.ok)),
    ]);
  }
}

class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), d = context.watch<BotjahDevice>(), p = context.read<Progress>();
    final b = Backdrop.all[d.scene.clamp(0, Backdrop.all.length - 1)], v = link.demo ? link.virtual : null;
    final fg = b.dark ? Colors.white : AppColors.ink;
    void pet() {
      if (v == null) link.pet();
      p.record(Act.pet);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [b.top, b.bottom])),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(children: [
        Row(children: [
          _Toggle(faceOnly: d.faceOnly, onChanged: (x) => d.setLook(faceOnly: x)),
          const Spacer(),
          _RoundButton(Icons.checkroom_rounded, 'Dandani', () => showDress(context)),
          const SizedBox(width: 8),
          _RoundButton(Icons.fullscreen_rounded, 'Mode meja', () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DeskScreen()))),
        ]),
        LayoutBuilder(builder: (_, c) {
          final s = c.maxWidth.clamp(200.0, 340.0);
          return d.faceOnly
              ? Padding(
                  padding: EdgeInsets.symmetric(vertical: s * .06),
                  child: GestureDetector(
                    key: const ValueKey('lcd'),
                    onTap: () {
                      v?.pet();
                      pet();
                    },
                    child: v == null ? ClipOval(child: CatFace(mood: d.mood, size: s * .84)) : BotjahLcd(virtual: v, size: s * .84),
                  ),
                )
              : Botjah3D(key: const ValueKey('b3d'), color: d.bodyColor, ears: d.ears, tail: d.tail, mood: d.mood, size: s, virtual: v, floor: b.floor, onPet: pet, onEar: (_) => p.record(Act.earTap));
        }),
        Text(
          d.faceOnly ? 'Ketuk mukanya untuk mengelus' : 'Geser untuk memutar, ketuk untuk mengelus',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
        ),
        const SizedBox(height: 10),
        const _LevelBar(),
      ]),
    );
  }
}

class _LevelBar extends StatelessWidget {
  const _LevelBar();
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text('Level ${p.level} · ${p.levelName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900))),
          Text(p.maxed ? '${p.xp} XP' : '${p.xp} / ${p.levelEnd} XP', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink2)),
        ]),
        const SizedBox(height: 6),
        Bar(p.levelProgress),
      ]),
    );
  }
}

class _Toggle extends StatelessWidget {
  final bool faceOnly;
  final ValueChanged<bool> onChanged;
  const _Toggle({required this.faceOnly, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const ShapeDecoration(color: AppColors.card, shape: StadiumBorder()),
        padding: const EdgeInsets.all(3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (v, t) in const [(false, '3D'), (true, 'Muka')])
            Semantics(
              button: true,
              selected: v == faceOnly,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: ShapeDecoration(color: v == faceOnly ? AppColors.ink : Colors.transparent, shape: const StadiumBorder()),
                  child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: v == faceOnly ? Colors.white : AppColors.ink)),
                ),
              ),
            ),
        ]),
      );
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _RoundButton(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => IconButton(tooltip: label, onPressed: onTap, icon: Icon(icon, size: 22), style: IconButton.styleFrom(backgroundColor: AppColors.card, foregroundColor: AppColors.ink, fixedSize: const Size(44, 44)));
}

class _ChatBar extends StatelessWidget {
  const _ChatBar();
  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AiChatScreen())),
        child: Row(children: [
          const Icon(Icons.chat_bubble_rounded, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text('Ngobrol dengan ${context.select<BotjahDevice, String>((d) => d.name)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16))),
          const Icon(Icons.arrow_forward_rounded, size: 20),
        ]),
      );
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  @override
  Widget build(BuildContext context) {
    void open(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    final items = [
      (Icons.edit_note_rounded, 'Tulis pesan', AppColors.accentBg, AppColors.accent, () => _message(context)),
      (Icons.timer_rounded, 'Fokus', AppColors.tealBg, AppColors.teal, () => open(const FocusScreen())),
      (Icons.extension_rounded, 'Tebak muka', AppColors.pinkBg, AppColors.pink, () => open(const GuessScreen())),
    ];
    return Row(children: [
      for (final (i, (icon, label, bg, fg, tap)) in items.indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Panel(
            color: bg,
            onTap: tap,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(children: [Icon(icon, color: fg, size: 26), const SizedBox(height: 4), Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: fg))]),
          ),
        ),
      ],
    ]);
  }

  Future<void> _message(BuildContext context) async {
    final link = context.read<BotjahLink>();
    if (!link.isConnected) return toast(context, 'Hubungkan BOTJAH dulu di Pengaturan.');
    final t = await askText(context, title: 'Tampilkan di layar BOTJAH', initial: 'Semangat ya!', ok: 'Kirim');
    if (t != null && t.isNotEmpty) link.notifyMessage('Pesan', t);
  }
}

class _MissionSummary extends StatelessWidget {
  const _MissionSummary();
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), left = p.daily.where((q) => !p.isDone(q)).toList(), gifts = p.waiting;
    return Panel(
      onTap: () => context.findAncestorStateOfType<AppRootState>()?.go(1),
      child: Row(children: [
        SizedBox.square(
          dimension: 48,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: p.doneToday / p.daily.length.clamp(1, 9), strokeWidth: 6, strokeCap: StrokeCap.round, color: AppColors.accent, backgroundColor: AppColors.card2)),
            Text('${p.doneToday}/${p.daily.length}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(gifts > 0 ? '$gifts hadiah menunggu' : left.isEmpty ? 'Semua misi beres' : 'Misi harian', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text(gifts > 0 ? 'Ambil XP-nya di halaman Misi' : left.isEmpty ? 'Misi baru datang besok' : left.first.title, maxLines: 2, style: const TextStyle(color: AppColors.ink2, fontSize: 14)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
      ]),
    );
  }
}

/// 0 berat .. 4 senang sekali
const moodChoices = [(MoodType.sad, 'Berat'), (MoodType.annoyed, 'Kesal'), (MoodType.idle, 'Biasa'), (MoodType.happy, 'Senang'), (MoodType.love, 'Hebat')];

class _MoodCheck extends StatelessWidget {
  const _MoodCheck();
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), now = p.moodToday;
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(now == null ? 'Bagaimana perasaanmu?' : 'Kamu merasa ${moodChoices[now].$2.toLowerCase()} hari ini', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Row(children: [
          for (final (i, (m, t)) in moodChoices.indexed)
            Expanded(child: Semantics(
              button: true,
              selected: now == i,
              label: t,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('rasa-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => p.setMood(i),
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: now == i ? AppColors.sun : Colors.transparent),
                    child: Opacity(opacity: now == null || now == i ? 1 : .45, child: FaceAvatar(mood: m.index, size: 46)),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: now == i ? AppColors.ink : AppColors.ink2))),
                ]),
              ),
            )),
        ]),
        if (p.moods.length > 1) ...[
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final (d, m) in p.moodWeek)
              Column(children: [
                m == null ? Container(width: 26, height: 26, decoration: const BoxDecoration(color: AppColors.card2, shape: BoxShape.circle)) : FaceAvatar(mood: moodChoices[m].$1.index, size: 26),
                const SizedBox(height: 3),
                Text(days[d.weekday - 1], style: const TextStyle(fontSize: 12, color: AppColors.ink2)),
              ]),
          ]),
        ],
      ]),
    );
  }
}

class _Water extends StatelessWidget {
  const _Water();
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), n = p.count(Act.water);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(children: [
        const Icon(Icons.water_drop_rounded, color: AppColors.teal, size: 28),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$n dari 8 gelas air', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Bar(n / 8, color: AppColors.teal, back: AppColors.tealBg),
          ]),
        ),
        const SizedBox(width: 8),
        IconButton(tooltip: 'Kurangi segelas', onPressed: n == 0 ? null : p.undoWater, icon: const Icon(Icons.remove_rounded)),
        IconButton(tooltip: 'Tambah segelas', onPressed: () => p.record(Act.water), icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: AppColors.tealBg, foregroundColor: AppColors.teal, fixedSize: const Size(44, 44))),
      ]),
    );
  }
}

/// Meniru kejadian di alat asli. Hanya tampil di mode tanpa alat.
class _Simulator extends StatelessWidget {
  const _Simulator();
  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), p = context.read<Progress>();
    if (!link.demo) return const SizedBox.shrink();
    final v = link.virtual;
    Widget b(String t, IconData i, VoidCallback f) => OutlinedButton.icon(onPressed: f, icon: Icon(i, size: 18), label: Text(t), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Heading('Coba seperti alat asli'),
      const Text('Tahan telinga kanan: rekam suara. Tahan telinga kiri: kirim pelukan. Ketuk telinga: ganti layar.', style: TextStyle(color: AppColors.ink2, fontSize: 14)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        b('Dua telinga', Icons.touch_app_rounded, () {
          v.tapEar(Ear.both);
          p.record(Act.earTap);
        }),
        b('Goyang', Icons.vibration_rounded, () {
          v.shake();
          p.record(Act.shake);
        }),
        b(v.charging ? 'Cabut charger' : 'Colok charger', Icons.bolt_rounded, () {
          v.setCharging(!v.charging);
          if (v.charging) p.record(Act.charge);
        }),
        b('Ekspresi', Icons.mood_rounded, () => _faces(context, v, p)),
      ]),
    ]);
  }

  void _faces(BuildContext context, VirtualBotjah v, Progress p) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: GridView.count(crossAxisCount: 5, shrinkWrap: true, mainAxisSpacing: 10, crossAxisSpacing: 10, children: [
              for (final m in MoodType.values)
                Semantics(
                  button: true,
                  label: BotjahDevice.moodName(m),
                  child: GestureDetector(
                    key: ValueKey('mood-${m.name}'),
                    onTap: () {
                      v.force(m, const Duration(seconds: 8));
                      p.record(Act.expression);
                      Navigator.pop(c);
                    },
                    child: FittedBox(child: FaceAvatar(mood: m.index, size: 80)),
                  ),
                ),
            ]),
          ),
        ),
      );
}
