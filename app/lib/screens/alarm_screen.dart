import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../models/alarm_model.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/progress.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Alarm yang berbunyi di BOTJAH. Dibuka dari Beranda.
class AlarmScreen extends StatelessWidget {
  const AlarmScreen({super.key});

  Future<void> _save(BuildContext context, List<AlarmModel> list) async {
    final link = context.read<BotjahLink>(), m = ScaffoldMessenger.of(context);
    context.read<Progress>().record(Act.alarm);
    await context.read<BotjahDevice>().setAlarms(list);
    if (!link.isConnected) return toastOn(m, tr('Tersimpan. Dikirim saat BOTJAH terhubung.', 'Saved. It will be sent once BOTJAH connects.'), icon: Icons.alarm_rounded);
    await link.syncAlarms();
    toastOn(m, tr('Alarm tersimpan di BOTJAH', 'Alarm saved to BOTJAH'), icon: Icons.alarm_rounded);
  }

  Future<void> _edit(BuildContext context, List<AlarmModel> all, [int? i]) async {
    final a = await showDialog<AlarmModel>(context: context, builder: (_) => _AlarmDialog(i == null ? null : all[i], i ?? all.length));
    if (a == null || !context.mounted) return;
    await _save(context, i == null ? [...all, a] : ([...all]..[i] = a));
  }

  @override
  Widget build(BuildContext context) {
    final all = context.watch<BotjahDevice>().alarms, full = all.length >= BotjahDevice.maxAlarms, demo = context.watch<BotjahDevice>().isDemo;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Alarm', 'Alarm'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        if (all.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text(tr('Belum ada alarm.', 'No alarms yet.'), style: const TextStyle(color: AppColors.ink2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, size: 20, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(child: Text(demo ? tr('Alarm berbunyi di alat BOTJAH, bukan di HP ini. Selama memakai BOTJAH virtual, alarm hanya tampil di layarnya tanpa suara saat aplikasi dibuka.', 'Alarms ring on the BOTJAH device, not on this phone. With the virtual BOTJAH, they only show on its screen, without sound, while the app is open.') : tr('Alarm berbunyi di alat BOTJAH, bukan di HP ini. Tetap berbunyi walau HP jauh atau mati.', 'Alarms ring on the BOTJAH device, not on this phone. They still ring when your phone is away or off.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
          ]),
        ),
        for (final (i, a) in all.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
              onTap: () => _edit(context, all, i),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.timeLabel, style: TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w900, color: a.enabled ? AppColors.ink : AppColors.ink3)),
                    Text(a.daysLabel, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
                  ]),
                ),
                Switch(value: a.enabled, onChanged: (v) => _save(context, [...all]..[i] = a.copyWith(enabled: v))),
                IconButton(tooltip: tr('Hapus alarm', 'Delete alarm'), icon: const Icon(Icons.delete_outline_rounded, color: AppColors.ink3), onPressed: () => _save(context, [...all]..removeAt(i))),
              ]),
            ),
          ),
        const SizedBox(height: 4),
        FilledButton.icon(onPressed: full ? null : () => _edit(context, all), icon: const Icon(Icons.add_rounded), label: Text(full ? tr('Sudah ${BotjahDevice.maxAlarms} alarm', '${BotjahDevice.maxAlarms} alarms is the limit') : tr('Tambah alarm', 'Add alarm'))),
      ]),
    );
  }
}

class _AlarmDialog extends StatefulWidget {
  final AlarmModel? old;
  final int slot;
  const _AlarmDialog(this.old, this.slot);
  @override
  State<_AlarmDialog> createState() => _AlarmDialogState();
}

class _AlarmDialogState extends State<_AlarmDialog> {
  late var _time = TimeOfDay(hour: widget.old?.hour ?? 7, minute: widget.old?.minute ?? 0);
  late int _days = widget.old?.daysMask ?? 62; // Senin sampai Jumat

  @override
  Widget build(BuildContext context) {
    final names = shortDays;
    String two(int v) => v.toString().padLeft(2, '0');
    return AlertDialog(
      title: Text(widget.old == null ? tr('Tambah alarm', 'Add alarm') : tr('Ubah alarm', 'Edit alarm')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Panel(
            key: const ValueKey('jam-alarm'),
            color: AppColors.accentBg,
            onTap: () async {
              final t = await pickTime(context, _time, title: tr('Jam alarm', 'Alarm time'));
              if (t != null && mounted) setState(() => _time = t);
            },
            child: Text('${two(_time.hour)}:${two(_time.minute)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 40, height: 1.1, fontWeight: FontWeight.w900, color: AppColors.accent)),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 2, alignment: WrapAlignment.center, children: [
            for (final i in const [1, 2, 3, 4, 5, 6, 0])
              FilterChip(
                label: Text(names[i]),
                showCheckmark: false,
                selected: _days >> i & 1 == 1,
                onSelected: (_) => setState(() => _days ^= 1 << i),
                backgroundColor: AppColors.card2,
                selectedColor: AppColors.accent,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: _days >> i & 1 == 1 ? Colors.white : AppColors.ink2),
              ),
          ]),
          if (_days == 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('Pilih paling sedikit satu hari.', 'Choose at least one day.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.pink))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Batal', 'Cancel'))),
        FilledButton(
          onPressed: _days == 0 ? null : () => Navigator.pop(context, AlarmModel(slot: widget.slot, hour: _time.hour, minute: _time.minute, daysMask: _days, tone: widget.old?.tone ?? 0, enabled: true)),
          child: Text(tr('Simpan', 'Save')),
        ),
      ],
    );
  }
}
