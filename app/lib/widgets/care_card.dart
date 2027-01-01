import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../services/progress.dart';
import '../services/water.dart';
import '../theme.dart';
import 'cat_face.dart';
import 'ui.dart';

/// Catatan minum pengguna. BOTJAH ikut minum tiap gelas dicatat.
class WaterCard extends StatelessWidget {
  const WaterCard({super.key});
  @override
  Widget build(BuildContext context) => _CareCard<Water>(
        act: Act.water,
        mood: MoodType.drinking,
        icon: Icons.water_drop_rounded,
        color: AppColors.teal,
        back: AppColors.tealBg,
        title: (n) => n == 0 ? tr('Kamu belum minum hari ini', 'No water yet today') : tr('Kamu sudah minum $n dari ${Water.goal} gelas', 'You had $n of ${Water.goal} glasses'),
        level: (v) => v < Progress.low ? tr('BOTJAH haus', 'BOTJAH is thirsty') : tr('Segar', 'Hydrated'),
        add: tr('Tambah segelas', 'Add a glass'),
        remove: tr('Kurangi segelas', 'Remove a glass'),
        remind: tr('Ingatkan aku minum', 'Remind me to drink'),
        reached: tr('Hebat, ${Water.goal} gelas hari ini tercapai!', 'Great, you reached ${Water.goal} glasses today!'),
        consume: (l, n) => l.drink(n),
      );
}

/// Catatan makan pengguna. Mencatat makan berarti memberi makan BOTJAH.
class MealCard extends StatelessWidget {
  const MealCard({super.key});
  @override
  Widget build(BuildContext context) => _CareCard<Meals>(
        act: Act.eat,
        mood: MoodType.eating,
        icon: Icons.restaurant_rounded,
        color: AppColors.amber,
        back: AppColors.amberBg,
        title: (n) => n == 0 ? tr('Kamu belum makan hari ini', 'No meals yet today') : tr('Kamu sudah makan $n dari ${Meals.goal} kali', 'You had $n of ${Meals.goal} meals'),
        level: (v) => v < Progress.low ? tr('BOTJAH lapar', 'BOTJAH is hungry') : tr('Kenyang', 'Full'),
        add: tr('Aku sudah makan', 'I have eaten'),
        remove: tr('Kurangi sekali makan', 'Remove a meal'),
        remind: tr('Ingatkan aku makan', 'Remind me to eat'),
        reached: tr('Hebat, makanmu hari ini lengkap!', 'Great, all meals done today!'),
        consume: (l, n) => l.eat(n),
      );
}

class _CareCard<R extends Reminder> extends StatelessWidget {
  final Act act;
  final MoodType mood;
  final IconData icon;
  final Color color, back;
  final String Function(int) title;
  final String Function(double) level;
  final String add, remove, remind, reached;
  final void Function(BotjahLink, int) consume;
  const _CareCard({required this.act, required this.mood, required this.icon, required this.color, required this.back, required this.title, required this.level, required this.add, required this.remove, required this.remind, required this.reached, required this.consume});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), w = context.watch<R>(), n = p.count(act), v = p.need(act);
    final busy = context.select<BotjahDevice, bool>((d) => d.mood == mood) && context.read<BotjahLink>().isConnected;
    void plus() {
      p.record(act);
      consume(context.read<BotjahLink>(), n + 1);
      if (n + 1 == w.target) toast(context, reached, icon: icon);
    }

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          child: Row(children: [
            // Panggung BOTJAH ada di atas layar, jadi makan dan minumnya diperlihatkan juga di sini
            SizedBox.square(
              dimension: 44,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: busy ? ClipOval(child: CatFace(mood: mood, size: 44)) : Icon(icon, color: color, size: 28),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title(n), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Bar(v, color: v < Progress.low ? AppColors.pink : color, back: back),
                const SizedBox(height: 3),
                Text('${level(v)} · ${(v * 100).round()}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: v < Progress.low ? AppColors.pink : AppColors.ink2)),
              ]),
            ),
            const SizedBox(width: 8),
            IconButton(tooltip: remove, onPressed: n == 0 ? null : () => p.undo(act), icon: const Icon(Icons.remove_rounded)),
            IconButton(tooltip: add, onPressed: plus, icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: back, foregroundColor: color, fixedSize: const Size(44, 44))),
          ]),
        ),
        const Divider(height: 1, color: AppColors.line),
        InkWell(
          onTap: () => showModalBottomSheet<void>(context: context, useSafeArea: true, isScrollControlled: true, builder: (_) => _ReminderSheet<R>(remind, back, color)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Row(children: [
              Icon(w.on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 22, color: w.on ? color : AppColors.ink3),
              const SizedBox(width: 16),
              Expanded(child: Text(w.on ? tr('Diingatkan ${w.times.map(Reminder.label).join(', ')}', 'Reminders at ${w.times.map(Reminder.label).join(', ')}') : remind, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink2))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ReminderSheet<R extends Reminder> extends StatelessWidget {
  final String title;
  final Color back, color;
  const _ReminderSheet(this.title, this.back, this.color);

  @override
  Widget build(BuildContext context) {
    final w = context.watch<R>(), n = context.watch<Notif>(), name = context.select<BotjahDevice, String>((d) => d.name);
    Future<void> add() async {
      final t = await pickTime(context, const TimeOfDay(hour: 10, minute: 0), title: tr('Jam pengingat', 'Reminder time'));
      if (t != null) await w.add(t.hour * 60 + t.minute);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                Text(n.supported ? tr('$name dan HP ini mengingatkanmu setiap hari', '$name and this phone remind you every day') : tr('$name mengingatkanmu setiap hari', '$name reminds you every day'), style: const TextStyle(fontSize: 14, color: AppColors.ink2)),
              ]),
            ),
            const SizedBox(width: 12),
            Switch(
              key: ValueKey(w is Water ? 'minum' : 'makan'),
              value: w.on,
              onChanged: (v) async {
                await w.enable(v);
                if (v) await n.ask();
              },
            ),
          ]),
          const SizedBox(height: 16),
          Opacity(
            opacity: w.on ? 1 : .5,
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final t in w.times)
                InputChip(
                  label: Text(Reminder.label(t), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink)),
                  backgroundColor: back,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  isEnabled: w.on,
                  deleteIconColor: color,
                  deleteButtonTooltipMessage: tr('Hapus jam ${Reminder.label(t)}', 'Remove ${Reminder.label(t)}'),
                  onDeleted: () => w.remove(t),
                ),
              if (w.times.length < Reminder.maxTimes)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18, color: AppColors.accent),
                  label: Text(tr('Tambah jam', 'Add a time'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.accent)),
                  backgroundColor: AppColors.accentBg,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: w.on ? add : null,
                ),
            ]),
          ),
          const SizedBox(height: 14),
          Text(tr('Berhenti sendiri setelah ${w.target} ${w is Water ? 'gelas' : 'kali makan'} tercapai.', 'Stops by itself after ${w.target} ${w is Water ? 'glasses' : 'meals'}.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          if (w.on && n.supported && !n.allowed)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.amber, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(tr('Izin notifikasi masih mati, jadi HP ini belum bisa mengingatkan.', 'Notification permission is still off, so this phone cannot remind you yet.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
                TextButton(onPressed: n.openSettings, child: Text(tr('Buka', 'Open'))),
              ]),
            ),
        ]),
      ),
    );
  }
}
