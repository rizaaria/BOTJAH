import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), w = context.watch<Water>(), n = p.count(Act.water);
    final drinking = context.select<BotjahDevice, bool>((d) => d.mood == MoodType.drinking) && context.read<BotjahLink>().isConnected;
    void add() {
      p.record(Act.water);
      context.read<BotjahLink>().drink(n + 1);
      if (n + 1 == Water.goal) toast(context, 'Hebat, ${Water.goal} gelas hari ini tercapai!', icon: Icons.water_drop_rounded);
    }

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          child: Row(children: [
            // Panggung BOTJAH ada di atas layar, jadi minumnya diperlihatkan juga di sini
            SizedBox.square(
              dimension: 44,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: drinking ? const ClipOval(child: CatFace(mood: MoodType.drinking, size: 44)) : const Icon(Icons.water_drop_rounded, color: AppColors.teal, size: 28),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n == 0 ? 'Kamu belum minum hari ini' : 'Kamu sudah minum $n dari ${Water.goal} gelas', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Bar(n / Water.goal, color: AppColors.teal, back: AppColors.tealBg),
              ]),
            ),
            const SizedBox(width: 8),
            IconButton(tooltip: 'Kurangi segelas', onPressed: n == 0 ? null : p.undoWater, icon: const Icon(Icons.remove_rounded)),
            IconButton(tooltip: 'Tambah segelas', onPressed: add, icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: AppColors.tealBg, foregroundColor: AppColors.teal, fixedSize: const Size(44, 44))),
          ]),
        ),
        const Divider(height: 1, color: AppColors.line),
        InkWell(
          onTap: () => showWaterReminder(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Row(children: [
              Icon(w.on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 22, color: w.on ? AppColors.teal : AppColors.ink3),
              const SizedBox(width: 16),
              Expanded(child: Text(w.on ? 'Diingatkan ${w.times.map(Water.label).join(', ')}' : 'Ingatkan aku minum', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink2))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
            ]),
          ),
        ),
      ]),
    );
  }
}

Future<void> showWaterReminder(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _ReminderSheet(),
    );

class _ReminderSheet extends StatelessWidget {
  const _ReminderSheet();

  @override
  Widget build(BuildContext context) {
    final w = context.watch<Water>(), n = context.watch<Notif>(), name = context.select<BotjahDevice, String>((d) => d.name);
    Future<void> add() async {
      final t = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 10, minute: 0),
        helpText: 'Jam pengingat',
        cancelText: 'Batal',
        confirmText: 'Simpan',
        hourLabelText: 'Jam',
        minuteLabelText: 'Menit',
        errorInvalidText: 'Jam tidak valid',
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
      );
      if (t != null) await w.add(t.hour * 60 + t.minute);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Ingatkan aku minum', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                Text(n.supported ? '$name dan HP ini mengingatkanmu setiap hari' : '$name mengingatkanmu setiap hari', style: const TextStyle(fontSize: 14, color: AppColors.ink2)),
              ]),
            ),
            const SizedBox(width: 12),
            Switch(
              key: const ValueKey('minum'),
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
                  label: Text(Water.label(t), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink)),
                  backgroundColor: AppColors.tealBg,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  isEnabled: w.on,
                  deleteIconColor: AppColors.teal,
                  deleteButtonTooltipMessage: 'Hapus jam ${Water.label(t)}',
                  onDeleted: () => w.remove(t),
                ),
              if (w.times.length < Water.maxTimes)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18, color: AppColors.accent),
                  label: const Text('Tambah jam', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.accent)),
                  backgroundColor: AppColors.accentBg,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: w.on ? add : null,
                ),
            ]),
          ),
          const SizedBox(height: 14),
          const Text('Berhenti sendiri setelah ${Water.goal} gelas tercapai.', style: TextStyle(fontSize: 13, color: AppColors.ink2)),
          if (w.on && n.supported && !n.allowed)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.amber, size: 20),
                const SizedBox(width: 10),
                const Expanded(child: Text('Izin notifikasi masih mati, jadi HP ini belum bisa mengingatkan.', style: TextStyle(fontSize: 13, color: AppColors.ink2))),
                TextButton(onPressed: n.openSettings, child: const Text('Buka')),
              ]),
            ),
        ]),
      ),
    );
  }
}
