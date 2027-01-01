import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/botjah_device.dart';
import '../services/ai_service.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../services/performa.dart';
import '../services/social.dart';
import '../services/updates.dart';
import '../widgets/ai_settings.dart';
import '../widgets/update_panel.dart';
import '../widgets/ui.dart';
import 'dress_sheet.dart';

/// Menu pendek. Isi yang panjang ada di halamannya masing-masing.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), d = context.watch<BotjahDevice>(), ai = context.watch<AiService>(), n = context.watch<Notif>(), s = context.watch<Social>(), u = context.watch<Updates>();
    void open(String title, List<Widget> body) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _Page(title, body)));
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        _StatusTile(link: link),
        const UpdatePanel(),
        const Heading('BOTJAH-ku'),
        MenuGroup([
          MenuRow(Icons.edit_rounded, 'Nama BOTJAH', sub: d.name, onTap: () async {
            final n = await askText(context, title: 'Nama BOTJAH', initial: d.name, max: 20);
            if (n != null && n.isNotEmpty) d.setName(n);
          }),
          MenuRow(Icons.checkroom_rounded, 'Dandani', sub: 'Warna, telinga, ekor, latar', onTap: () => showDress(context)),
          MenuRow(Icons.volume_up_rounded, 'Layar dan suara', sub: 'Kecerahan dan volume', onTap: () => open('Layar dan suara', const [_Levels()])),
          MenuRow(Icons.touch_app_rounded, 'Panduan telinga', sub: 'Arti ketukan dan sentuhan lama', onTap: () => open('Telinga', const [_EarGuide()])),
        ]),
        const Heading('Aplikasi'),
        MenuGroup([
          MenuRow(Icons.auto_awesome_rounded, 'AI', sub: ai.label, onTap: () => open('AI', const [AiSettings()])),
          if (n.supported)
            MenuRow(
              Icons.notifications_rounded,
              'Notifikasi',
              sub: !n.on ? 'Mati saat aplikasi ditutup' : n.allowed && n.unlimited ? 'Menyala' : 'Menyala, tapi perlu izin',
              trailing: n.on && !(n.allowed && n.unlimited) ? const Icon(Icons.error_outline_rounded, color: AppColors.amber) : null,
              onTap: () => open('Notifikasi', const [_NotifPanel()]),
            ),
          MenuRow(
            Icons.animation_rounded,
            'Animasi halus',
            sub: 'Lebih mulus, tapi lebih berat dan boros baterai',
            trailing: Switch(key: const ValueKey('halus'), value: context.watch<Performa>().smooth, onChanged: context.read<Performa>().setSmooth),
          ),
        ]),
        if (s.enabled) ...[
          const Heading('Akun teman'),
          MenuGroup([
            MenuRow(Icons.person_rounded, 'Nama panggilan', sub: s.nickname, onTap: () async {
              final n = await askText(context, title: 'Nama panggilan', initial: s.nickname, max: 20, note: 'Nama ini yang dilihat teman-temanmu.');
              if (n != null && n.isNotEmpty) s.rename(n);
            }),
            MenuRow(Icons.person_off_rounded, 'Hapus akun teman', sub: 'Semua teman dan obrolan di HP ini', color: AppColors.pink, onTap: () async {
              if (await confirm(context, title: 'Hapus akun teman?', body: 'Semua teman, pasangan, dan obrolan di HP ini dihapus. Ini tidak bisa dibatalkan.', ok: 'Hapus')) await s.disable();
            }),
          ]),
        ],
        const Heading('Lainnya'),
        MenuGroup([
          MenuRow(Icons.system_update_rounded, 'Cek pembaruan', sub: u.checking ? 'Mengecek...' : 'Versi $appVersion', onTap: () async {
            final ok = await u.check(force: true);
            if (!context.mounted) return;
            toast(context, !ok ? 'Tidak bisa mengecek. Periksa internet.' : u.app != null || u.firmwareFor(d) != null ? 'Ada pembaruan. Lihat di bagian atas halaman ini.' : 'Semua sudah versi terbaru.');
          }),
          MenuRow(Icons.info_rounded, 'Tentang BOTJAH', sub: 'Kode alat, firmware, lisensi', onTap: () => open('Tentang', const [_About()])),
        ]),
      ]),
    );
  }
}

class _Page extends StatelessWidget {
  final String title;
  final List<Widget> body;
  const _Page(this.title, this.body);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: body),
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

class _Levels extends StatefulWidget {
  const _Levels();
  @override
  State<_Levels> createState() => _LevelsState();
}

class _LevelsState extends State<_Levels> {
  late final _link = context.read<BotjahLink>();
  late double _brightness = _link.brightness / 100, _volume = _link.volume / 100;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Panel(
          child: Column(children: [
            _SliderRow(label: 'Kecerahan', value: _brightness, onChanged: (v) {
              setState(() => _brightness = v);
              _link.setLevels(brightness: (v * 100).round());
            }),
            const Divider(height: 16, color: AppColors.line),
            _SliderRow(label: 'Volume', value: _volume, onChanged: (v) {
              setState(() => _volume = v);
              _link.setLevels(volume: (v * 100).round());
            }),
          ]),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(4, 10, 4, 0), child: Text('Bisa juga diatur dari menu di BOTJAH: ketuk kedua telinga bersamaan.', style: TextStyle(fontSize: 13, color: AppColors.ink2))),
      ]);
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

/// Sama dengan onEar di firmware.
class _EarGuide extends StatelessWidget {
  const _EarGuide();
  @override
  Widget build(BuildContext context) => MenuGroup([
        for (final (i, t, s) in const [
          (Icons.mic_rounded, 'Tahan telinga kanan', 'Bicara selama ditahan. Suaramu dikirim ke aplikasi.'),
          (Icons.favorite_rounded, 'Tahan telinga kiri', 'Kirim pelukan. Bila punya pasangan, langsung sampai ke dia.'),
          (Icons.swipe_rounded, 'Ketuk kanan atau kiri', 'Ganti layar: muka, jam, alarm, status.'),
          (Icons.menu_rounded, 'Ketuk keduanya', 'Buka menu di BOTJAH. Ketuk keduanya lagi untuk memilih.'),
          (Icons.home_rounded, 'Tahan keduanya', 'Kembali ke muka.'),
          (Icons.alarm_off_rounded, 'Saat alarm berbunyi', 'Sentuh telinga mana saja untuk mematikannya.'),
        ])
          MenuRow(i, t, sub: s, trailing: const SizedBox.shrink()),
      ]);
}

class _About extends StatelessWidget {
  const _About();
  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), i = link.device.info;
    const gap = Divider(height: 20, color: AppColors.line);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        child: Column(children: [
          const _InfoRow('Versi aplikasi', appVersion),
          gap,
          _InfoRow('Firmware', link.demo ? 'virtual' : i?.firmware ?? '-'),
          gap,
          _InfoRow('Kode alat', link.demo ? 'virtual' : i?.code ?? '-'),
          gap,
          const _InfoRow('Board', 'ESP32-C3 Super Mini'),
        ]),
      ),
      const SizedBox(height: 8),
      TextButton(onPressed: () => showLicensePage(context: context, applicationName: 'BOTJAH'), child: const Text('Lisensi perangkat lunak')),
    ]);
  }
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
