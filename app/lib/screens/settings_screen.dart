import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../models/alarm_model.dart';
import '../services/performa.dart';
import '../services/progress.dart';
import '../services/social.dart';
import '../services/updates.dart';
import '../widgets/ai_settings.dart';
import '../widgets/update_panel.dart';
import '../widgets/ui.dart';
import 'dress_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<AlarmModel> get _alarms => context.read<BotjahDevice>().alarms;

  Future<void> _save(List<AlarmModel> list) async {
    final p = context.read<Progress>();
    await context.read<BotjahDevice>().setAlarms(list);
    p.record(Act.alarm);
    if (mounted) await _syncAlarms();
  }

  Future<void> _syncAlarms() async {
    final link = context.read<BotjahLink>();
    if (!link.isConnected) return;
    await link.syncAlarms();
    if (!mounted) return;
    toast(context, 'Alarm tersimpan di BOTJAH', icon: Icons.alarm_rounded);
  }

  Future<void> _addAlarm() async {
    if (_alarms.length >= 5) {
      toast(context, 'Paling banyak 5 alarm.');
      return;
    }
    final result = await showDialog<AlarmModel>(
      context: context,
      builder: (_) => _AlarmDialog(slot: _alarms.length),
    );
    if (result != null) {
      await _save([..._alarms, result]);
    }
  }

  void _toggleAlarm(int idx, bool enabled) {
    _save([..._alarms]..[idx] = _alarms[idx].copyWith(enabled: enabled));
  }

  void _deleteAlarm(int idx) {
    _save([..._alarms]..removeAt(idx));
  }

  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>();
    final alarms = context.watch<BotjahDevice>().alarms;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const UpdatePanel(),
          const Heading('BOTJAH-ku'),
          _StatusTile(link: link),
          const SizedBox(height: 8),
          _NavTile(Icons.edit_rounded, 'Nama BOTJAH', context.watch<BotjahDevice>().name, () async {
            final d = context.read<BotjahDevice>();
            final n = await askText(context, title: 'Nama BOTJAH', initial: d.name, max: 20);
            if (n != null && n.isNotEmpty) d.setName(n);
          }),
          const SizedBox(height: 8),
          _NavTile(Icons.checkroom_rounded, 'Dandani', 'Warna, telinga, ekor, latar', () => showDress(context)),
          const SizedBox(height: 8),
          const _DeviceSettingsTile(),
          const Heading('Alarm'),
          ...alarms.asMap().entries.map((e) => _AlarmTile(
            alarm: e.value,
            onToggle: (v) => _toggleAlarm(e.key, v),
            onDelete: () => _deleteAlarm(e.key),
          )),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(backgroundColor: AppColors.card, minimumSize: const Size.fromHeight(52)),
            onPressed: _addAlarm,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah Alarm'),
          ),
          if (context.watch<Notif>().supported) ...[
            const Heading('Notifikasi'),
            const _NotifPanel(),
          ],
          const Heading('Tampilan'),
          Panel(
            child: Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Animasi hemat', style: TextStyle(fontWeight: FontWeight.w900)),
                  Text('Lebih ringan dan irit baterai, gerakan BOTJAH sedikit kurang halus', style: TextStyle(fontSize: 13, color: AppColors.ink2)),
                ]),
              ),
              const SizedBox(width: 12),
              Switch(key: const ValueKey('hemat'), value: context.watch<Performa>().on, onChanged: context.read<Performa>().set),
            ]),
          ),
          const Heading('AI'),
          const AiSettings(),
          if (context.watch<Social>().enabled) ...[
            const Heading('Akun teman'),
            _NavTile(Icons.person_rounded, 'Nama panggilan', context.watch<Social>().nickname, () async {
              final s = context.read<Social>();
              final n = await askText(context, title: 'Nama panggilan', initial: s.nickname, max: 20, note: 'Nama ini yang dilihat teman-temanmu.');
              if (n != null && n.isNotEmpty) s.rename(n);
            }),
            const SizedBox(height: 8),
            _NavTile(Icons.person_off_rounded, 'Hapus akun teman', 'Semua teman dan obrolan di HP ini', () async {
              final s = context.read<Social>();
              if (await confirm(context, title: 'Hapus akun teman?', body: 'Semua teman, pasangan, dan obrolan di HP ini dihapus. Ini tidak bisa dibatalkan.', ok: 'Hapus')) await s.disable();
            }),
          ],
          const Heading('Tentang'),
          _AboutTile(link: link),
          const SizedBox(height: 8),
          _NavTile(Icons.system_update_rounded, 'Cek pembaruan', context.watch<Updates>().checking ? 'Mengecek...' : 'Aplikasi, firmware, dan latar', () async {
            final u = context.read<Updates>(), d = context.read<BotjahDevice>();
            final ok = await u.check(force: true);
            if (!context.mounted) return;
            toast(context, !ok ? 'Tidak bisa mengecek. Periksa internet.' : u.app != null || u.firmwareFor(d) != null ? 'Ada pembaruan. Lihat di bagian atas halaman ini.' : 'Semua sudah versi terbaru.');
          }),
          const SizedBox(height: 8),
          TextButton(onPressed: () => showLicensePage(context: context, applicationName: 'BOTJAH'), child: const Text('Lisensi perangkat lunak')),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _NavTile(this.icon, this.title, this.sub, this.onTap);
  @override
  Widget build(BuildContext context) => Panel(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Icon(icon, color: AppColors.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
        ]),
      );
}

class _NotifPanel extends StatelessWidget {
  const _NotifPanel();
  @override
  Widget build(BuildContext context) {
    final n = context.watch<Notif>();
    Widget fix(String t, String b, VoidCallback f) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.amber, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(t, style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
            TextButton(onPressed: f, child: Text(b)),
          ]),
        );
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Terima saat aplikasi ditutup', style: TextStyle(fontWeight: FontWeight.w900)),
              Text('Pelukan, pesan, dan suara dari teman dan BOTJAH', style: TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
          ),
          Switch(key: const ValueKey('notif'), value: n.on, onChanged: n.enable),
        ]),
        if (n.on && !n.allowed) fix('Izin notifikasi masih mati.', 'Buka', n.openSettings),
        if (n.on && !n.unlimited) fix('Supaya tidak telat, izinkan berjalan tanpa batas baterai.', 'Izinkan', n.askUnlimited),
        if (n.on)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Di Xiaomi, Oppo, Vivo, atau Realme, nyalakan juga "Mulai otomatis" untuk BOTJAH di pengaturan HP.', style: TextStyle(fontSize: 13, color: AppColors.ink3)),
          ),
      ]),
    );
  }
}

class _StatusTile extends StatelessWidget {
  final BotjahLink link;
  const _StatusTile({required this.link});

  @override
  Widget build(BuildContext context) {
    final on = link.isConnected, code = !link.demo && !on && link.ble.needsCode;
    final (label, action) = link.demo
        ? ('Pakai alat asli', () => link.forgetDevice())
        : (
            'Lepas alat',
            () async {
              if (await confirm(context, title: 'Lepas BOTJAH ini?', body: 'Kamu bisa menghubungkannya lagi, atau memakai BOTJAH lain. Alarm dan temanmu tetap ada.', ok: 'Lepas')) link.forgetDevice();
            }
          );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(
            link.demo ? Icons.smart_toy_rounded : on ? Icons.bluetooth_connected_rounded : Icons.bluetooth_disabled_rounded,
            color: on ? AppColors.teal : AppColors.ink3,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(link.demo ? 'BOTJAH virtual' : on ? 'BOTJAH terhubung' : link.ble.pairing ? 'Menunggu kode' : code ? 'Perlu kode' : 'Tidak terhubung',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink)),
                Text(link.demo ? 'Berjalan tanpa alat' : on ? 'Tersambung sendiri saat dekat' : link.ble.pairing || code ? 'BOTJAH menampilkan 6 angka di layarnya untuk dimasukkan di HP ini.' : 'Dicari terus. Sentuh telinganya bila sedang tidur.',
                    style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .34),
            child: TextButton(onPressed: action, child: Text(label, textAlign: TextAlign.end, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          ),
        ]),
        if (code) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: link.ble.enterCode, child: const Text('Masukkan kode'))),
      ]),
    );
  }
}

class _AlarmTile extends StatelessWidget {
  final AlarmModel alarm;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;
  const _AlarmTile({required this.alarm, required this.onToggle, required this.onDelete});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(alarm.timeLabel,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700,
                      color: alarm.enabled ? AppColors.ink : AppColors.ink3)),
              Text(alarm.daysLabel, style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
            ],
          ),
        ),
        Switch(
          value: alarm.enabled,
          onChanged: onToggle,
        ),
        IconButton(
          tooltip: 'Hapus alarm',
          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.ink3, size: 20),
          onPressed: onDelete,
        ),
      ],
    ),
  );
}

class _DeviceSettingsTile extends StatefulWidget {
  const _DeviceSettingsTile();

  @override
  State<_DeviceSettingsTile> createState() => _DeviceSettingsTileState();
}

class _DeviceSettingsTileState extends State<_DeviceSettingsTile> {
  double _brightness = 1;
  double _volume = .6;

  @override
  void initState() {
    super.initState();
    final link = context.read<BotjahLink>();
    if (link.demo) {
      _brightness = link.virtual.brightness / 100;
      _volume = link.virtual.volume / 100;
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
    child: Column(
      children: [
        _SliderRow(label: 'Kecerahan', value: _brightness, onChanged: (v) {
          setState(() => _brightness = v);
          context.read<BotjahLink>().setLevels(brightness: (v * 100).round());
        }),
        const Divider(height: 16, color: AppColors.line),
        _SliderRow(label: 'Volume', value: _volume, onChanged: (v) {
          setState(() => _volume = v);
          context.read<BotjahLink>().setLevels(volume: (v * 100).round());
        }),
      ],
    ),
  );
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  const _SliderRow({required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 80, child: Text(label, softWrap: false, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15), style: const TextStyle(fontSize: 13, color: AppColors.ink))),
      Expanded(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.accent,
            inactiveTrackColor: AppColors.line,
            thumbColor: AppColors.accent,
            overlayColor: AppColors.accentBg,
          ),
          child: Slider(value: value, onChanged: onChanged),
        ),
      ),
      Text('${(value * 100).round()}%', style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
    ],
  );
}

class _AboutTile extends StatelessWidget {
  final BotjahLink link;
  const _AboutTile({required this.link});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
    child: Column(
      children: [
        _InfoRow('Firmware', link.demo ? 'virtual' : link.device.info?.firmware ?? '-'),
        const Divider(height: 16, color: AppColors.line),
        _InfoRow('Board', 'ESP32-C3 Super Mini'),
        const Divider(height: 16, color: AppColors.line),
        _InfoRow('Kode alat', link.demo ? 'virtual' : link.device.info?.code ?? '-'),
        const Divider(height: 16, color: AppColors.line),
        _InfoRow('Versi aplikasi', appVersion),
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
      Text(value, style: const TextStyle(fontSize: 13, color: AppColors.ink, fontWeight: FontWeight.w500)),
    ],
  );
}

// ── Alarm Dialog ──────────────────────────────────────────────────────────
class _AlarmDialog extends StatefulWidget {
  final int slot;
  const _AlarmDialog({required this.slot});

  @override
  State<_AlarmDialog> createState() => _AlarmDialogState();
}

class _AlarmDialogState extends State<_AlarmDialog> {
  int _hour = 7;
  int _minute = 0;
  int _daysMask = 62; // Mon-Fri default (0b0111110)
  int _tone = 0;

  @override
  Widget build(BuildContext context) {
    const days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    return AlertDialog(
      title: const Text('Tambah Alarm'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Time picker row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TimeSpinner(value: _hour, max: 23, onChanged: (v) => setState(() => _hour = v)),
              const Text(' : ', style: TextStyle(fontSize: 24, color: AppColors.ink, fontWeight: FontWeight.w700)),
              _TimeSpinner(value: _minute, max: 59, onChanged: (v) => setState(() => _minute = v)),
            ],
          ),
          const SizedBox(height: 16),
          // Days
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(7, (i) {
              final selected = (_daysMask >> i) & 1 == 1;
              return GestureDetector(
                onTap: () => setState(() => _daysMask ^= (1 << i)),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.accentBg : AppColors.card2,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: selected ? AppColors.accent : AppColors.line, width: 1.5),
                  ),
                  child: Text(days[i], style: TextStyle(fontSize: 13, color: selected ? AppColors.accent : AppColors.ink2, fontWeight: FontWeight.w600)),
                ),
              );
            }),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(
          onPressed: () => Navigator.pop(context, AlarmModel(
            slot: widget.slot, hour: _hour, minute: _minute,
            daysMask: _daysMask, tone: _tone, enabled: true,
          )),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _TimeSpinner extends StatelessWidget {
  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  const _TimeSpinner({required this.value, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      GestureDetector(
        onTap: () => onChanged((value + 1) % (max + 1)),
        child: const Icon(Icons.keyboard_arrow_up_rounded, color: AppColors.accent, size: 28),
      ),
      Text(value.toString().padLeft(2, '0'),
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.ink)),
      GestureDetector(
        onTap: () => onChanged(value == 0 ? max : value - 1),
        child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.accent, size: 28),
      ),
    ],
  );
}
