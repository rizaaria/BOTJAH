import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../main.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/inbox.dart';
import '../services/progress.dart';
import '../services/virtual_botjah.dart';
import '../services/updates.dart';
import '../theme.dart';
import '../widgets/backdrop_box.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/botjah_lcd.dart';
import '../widgets/cat_face.dart';
import '../widgets/inbox_card.dart';
import '../widgets/ui.dart';
import '../widgets/care_card.dart';
import 'ai_chats_screen.dart';
import 'alarm_screen.dart';
import 'dress_sheet.dart';
import 'play_screens.dart';
import 'recap_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const _TopRow(),
            const SizedBox(height: 12),
            const _Stage(),
            const SizedBox(height: 12),
            const _ChatBar(),
            const SizedBox(height: 12),
            const _Shortcuts(),
            Heading(tr('Hari ini', 'Today')),
            const _MissionSummary(),
            const SizedBox(height: 10),
            const _MoodCheck(),
            const SizedBox(height: 10),
            const MealCard(),
            const SizedBox(height: 10),
            const WaterCard(),
            const SizedBox(height: 10),
            const _RecapRow(),
            const _FromDevice(),
            const _Simulator(),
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
          Text(l.isConnected ? '${d.moodLabel}${l.demo ? ' · virtual' : ''}' : tr('Tidak terhubung', 'Not connected'), style: const TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w700, fontSize: 14)),
        ]),
      ),
      if (p.streak > 0) ...[
        Semantics(label: tr('Runtutan ${p.streak} hari', '${p.streak} day streak'), child: Pill('${p.streak}', icon: Icons.local_fire_department_rounded, color: p.streakSafe ? AppColors.amber : AppColors.ink3)),
        const SizedBox(width: 6),
      ],
      if (l.isConnected)
        Semantics(label: tr('Baterai ${d.batteryPercent} persen', 'Battery ${d.batteryPercent} percent'), child: Pill('${d.batteryPercent}%', icon: d.batteryPercent < 15 ? Icons.battery_alert_rounded : Icons.battery_full_rounded, color: d.batteryPercent < 15 ? AppColors.pink : AppColors.ok)),
    ]);
  }
}

class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), d = context.watch<BotjahDevice>(), p = context.read<Progress>();
    context.watch<Updates>(); // latar tambahan bisa datang belakangan
    final b = Backdrop.of(d.scene), v = link.demo ? link.virtual : null;
    final fg = b.dark ? Colors.white : AppColors.ink;
    void pet() {
      if (v == null) link.pet();
      p.record(Act.pet);
    }

    return BackdropBox(
      b,
      radius: 30,
      child: Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 14), child: Column(children: [
        Row(children: [
          Segments(['3D', tr('Muka', 'Face')], d.faceOnly ? 1 : 0, (i) => d.setLook(faceOnly: i == 1)),
          const Spacer(),
          _RoundButton(Icons.checkroom_rounded, tr('Dandani', 'Dress up'), () => showDress(context)),
          const SizedBox(width: 8),
          _RoundButton(Icons.fullscreen_rounded, tr('Mode meja', 'Desk mode'), () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DeskScreen()))),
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
              : Botjah3D(key: const ValueKey('b3d'), color: d.bodyColor, ears: d.ears, tail: d.tail, hat: d.hat, outfit: d.outfit, mood: d.mood, size: s, virtual: v, floor: b.floor, onPet: pet, onEar: (_) => p.record(Act.earTap));
        }),
        Text(
          d.faceOnly ? tr('Ketuk mukanya untuk mengelus', 'Tap the face to pet') : tr('Geser untuk memutar, ketuk untuk mengelus', 'Drag to turn, tap to pet'),
          textAlign: TextAlign.center,
          style: TextStyle(shadows: b.glow, fontSize: 13, fontWeight: FontWeight.w700, color: fg),
        ),
        const SizedBox(height: 10),
        const _LevelBar(),
      ])),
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
        const SizedBox(height: 9),
        Row(children: [
          for (final (i, (a, icon, c, back, label)) in [
            (Act.eat, Icons.restaurant_rounded, AppColors.amber, AppColors.amberBg, tr('Kenyang', 'Fullness')),
            (Act.water, Icons.water_drop_rounded, AppColors.teal, AppColors.tealBg, tr('Segar', 'Hydration')),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(
              child: Semantics(
                label: '$label ${(p.need(a) * 100).round()}%',
                child: Row(children: [
                  Icon(icon, size: 17, color: p.isLow(a) ? AppColors.pink : c),
                  const SizedBox(width: 8),
                  Expanded(child: Bar(p.need(a), color: p.isLow(a) ? AppColors.pink : c, back: back)),
                ]),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

class _RecapRow extends StatelessWidget {
  const _RecapRow();
  @override
  Widget build(BuildContext context) => MenuGroup([
        MenuRow(Icons.insights_rounded, tr('Rekap bulanan', 'Monthly recap'), sub: tr('Perasaan, minum, makan, dan lainnya', 'Feelings, water, meals, and more'), onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RecapScreen()))),
      ]);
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
        onPressed: () => openAiChats(context),
        child: Row(children: [
          const Icon(Icons.chat_bubble_rounded, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(tr('Ngobrol dengan ${context.select<BotjahDevice, String>((d) => d.name)}', 'Chat with ${context.select<BotjahDevice, String>((d) => d.name)}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16))),
          const Icon(Icons.arrow_forward_rounded, size: 20),
        ]),
      );
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  @override
  Widget build(BuildContext context) {
    void open(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    final next = context.select<BotjahDevice, int>((d) => d.alarms.where((a) => a.enabled).length);
    final items = [
      (Icons.alarm_rounded, next == 0 ? 'Alarm' : 'Alarm ($next)', AppColors.amberBg, AppColors.amber, () => open(const AlarmScreen())),
      (Icons.edit_note_rounded, tr('Tulis pesan', 'Message'), AppColors.accentBg, AppColors.accent, () => _message(context)),
      (Icons.timer_rounded, tr('Fokus', 'Focus'), AppColors.tealBg, AppColors.teal, () => open(const FocusScreen())),
      (Icons.extension_rounded, tr('Tebak muka', 'Guess face'), AppColors.pinkBg, AppColors.pink, () => open(const GuessScreen())),
    ];
    Widget tile((IconData, String, Color, Color, VoidCallback) x) {
      final (icon, label, bg, fg, tap) = x;
      return Expanded(
        child: Panel(
          color: bg,
          onTap: tap,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          child: Row(children: [Icon(icon, color: fg, size: 24), const SizedBox(width: 10), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: fg)))]),
        ),
      );
    }

    return Column(children: [
      Row(children: [tile(items[0]), const SizedBox(width: 10), tile(items[1])]),
      const SizedBox(height: 10),
      Row(children: [tile(items[2]), const SizedBox(width: 10), tile(items[3])]),
    ]);
  }

  Future<void> _message(BuildContext context) async {
    final link = context.read<BotjahLink>();
    if (!link.isConnected) return toast(context, tr('Hubungkan BOTJAH dulu di Pengaturan.', 'Connect BOTJAH in Settings first.'));
    final t = await askText(context, title: tr('Tampilkan di layar BOTJAH', 'Show on BOTJAH\'s screen'), hint: tr('Semangat ya!', 'You can do it!'), max: 300, lines: 4, note: tr('Pesan panjang dibagi jadi beberapa halaman. Ketuk telinga kanan untuk halaman berikutnya.', 'Long messages are split into pages. Tap the right ear for the next page.'), ok: tr('Kirim', 'Send'));
    if (t != null && t.isNotEmpty) link.notifyMessage(tr('Pesan', 'Message'), t);
  }
}

/// Hanya muncul bila ada kiriman. Caranya dijelaskan di Pengaturan > Panduan telinga.
class _FromDevice extends StatelessWidget {
  const _FromDevice();
  @override
  Widget build(BuildContext context) => context.watch<Inbox>().items.isEmpty
      ? const SizedBox.shrink()
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Heading(tr('Dari BOTJAH', 'From BOTJAH')), const InboxCard()]);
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
            Text(gifts > 0 ? tr('$gifts hadiah menunggu', '$gifts ${gifts == 1 ? 'reward' : 'rewards'} waiting') : left.isEmpty ? tr('Semua misi beres', 'All missions done') : tr('Misi harian', 'Daily missions'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text(gifts > 0 ? tr('Ambil XP-nya di halaman Misi', 'Collect your XP on the Missions page') : left.isEmpty ? tr('Misi baru datang besok', 'New missions come tomorrow') : left.first.title, maxLines: 2, style: const TextStyle(color: AppColors.ink2, fontSize: 14)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
      ]),
    );
  }
}

/// 0 berat .. 4 senang sekali
List<(MoodType, String)> get moodChoices => [(MoodType.sad, tr('Berat', 'Rough')), (MoodType.annoyed, tr('Kesal', 'Annoyed')), (MoodType.idle, tr('Biasa', 'Okay')), (MoodType.happy, tr('Senang', 'Happy')), (MoodType.love, tr('Hebat', 'Great'))];

class _MoodCheck extends StatelessWidget {
  const _MoodCheck();
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), now = p.moodToday;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(now == null ? tr('Bagaimana perasaanmu?', 'How are you feeling?') : tr('Kamu merasa ${moodChoices[now].$2.toLowerCase()} hari ini', 'You feel ${moodChoices[now].$2.toLowerCase()} today'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                Text(shortDays[d.weekday % 7], style: const TextStyle(fontSize: 12, color: AppColors.ink2)),
              ]),
          ]),
        ],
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
      Heading(tr('Coba seperti alat asli', 'Try it like the real device')),
      Text(tr('Tahan telinga kanan: rekam suara. Tahan telinga kiri: kirim pelukan. Ketuk telinga: ganti layar.', 'Hold right ear: record voice. Hold left ear: send a hug. Tap an ear: change screen.'), style: const TextStyle(color: AppColors.ink2, fontSize: 14)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        b(tr('Dua telinga', 'Both ears'), Icons.touch_app_rounded, () {
          v.tapEar(Ear.both);
          p.record(Act.earTap);
        }),
        b(tr('Goyang', 'Shake'), Icons.vibration_rounded, () {
          v.shake();
          p.record(Act.shake);
        }),
        b(v.charging ? tr('Cabut charger', 'Unplug charger') : tr('Colok charger', 'Plug in charger'), Icons.bolt_rounded, () {
          v.setCharging(!v.charging);
          if (v.charging) p.record(Act.charge);
        }),
        b(tr('Ekspresi', 'Expressions'), Icons.mood_rounded, () => _faces(context, v, p)),
      ]),
    ]);
  }

  void _faces(BuildContext context, VirtualBotjah v, Progress p) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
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
