import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../theme.dart';
import '../models/botjah_device.dart';
import '../services/ai_service.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../services/performa.dart';
import '../services/social.dart';
import '../services/talk.dart';
import '../services/updates.dart';
import '../widgets/ai_settings.dart';
import '../widgets/update_panel.dart';
import '../widgets/ui.dart';
import 'dress_sheet.dart';
import 'wifi_screen.dart';

/// Menu pendek. Isi yang panjang ada di halamannya masing-masing.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final link = context.watch<BotjahLink>(), d = context.watch<BotjahDevice>(), ai = context.watch<AiService>(), n = context.watch<Notif>(), s = context.watch<Social>(), u = context.watch<Updates>();
    void open(String title, List<Widget> body) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _Page(title, body)));
    return Scaffold(
      appBar: AppBar(title: Text(tr('Pengaturan', 'Settings'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        _StatusTile(link: link),
        const UpdatePanel(),
        Heading(tr('BOTJAH-ku', 'My BOTJAH')),
        MenuGroup([
          MenuRow(Icons.edit_rounded, tr('Nama BOTJAH', 'BOTJAH\'s name'), sub: d.name, onTap: () async {
            final n = await askText(context, title: tr('Nama BOTJAH', 'BOTJAH\'s name'), initial: d.name, max: 20);
            if (n != null && n.isNotEmpty) d.setName(n);
          }),
          MenuRow(Icons.checkroom_rounded, tr('Dandani', 'Dress up'), sub: tr('Warna, telinga, ekor, latar', 'Color, ears, tail, backdrop'), onTap: () => showDress(context)),
          MenuRow(Icons.wifi_rounded, tr('Wi-Fi BOTJAH', 'BOTJAH Wi-Fi'), sub: wifiLabel(link), onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const WifiScreen()))),
          MenuRow(Icons.volume_up_rounded, tr('Layar dan suara', 'Screen and sound'), sub: tr('Kecerahan dan volume', 'Brightness and volume'), onTap: () => open(tr('Layar dan suara', 'Screen and sound'), const [_Levels()])),
          MenuRow(Icons.touch_app_rounded, tr('Panduan telinga', 'Ear guide'), sub: tr('Arti ketukan dan sentuhan lama', 'What taps and holds do'), onTap: () => open(tr('Telinga', 'Ears'), const [_EarGuide()])),
        ]),
        Heading(tr('Aplikasi', 'App')),
        MenuGroup([
          MenuRow(Icons.translate_rounded, tr('Bahasa', 'Language'), sub: Lang.names[Lang.code], onTap: () => pickLanguage(context)),
          MenuRow(Icons.auto_awesome_rounded, 'AI', sub: ai.label, onTap: () => open('AI', const [_VoiceSettings(), SizedBox(height: 12), AiSettings()])),
          if (n.supported)
            MenuRow(
              Icons.notifications_rounded,
              tr('Notifikasi', 'Notifications'),
              sub: !n.on ? tr('Mati saat aplikasi ditutup', 'Off when the app is closed') : _notifOk(n) ? tr('Menyala', 'On') : tr('Menyala, tapi perlu izin', 'On, but needs permission'),
              trailing: n.on && !_notifOk(n) ? const Icon(Icons.error_outline_rounded, color: AppColors.amber) : null,
              onTap: () => open(tr('Notifikasi', 'Notifications'), const [_NotifPanel()]),
            ),
          MenuRow(
            Icons.animation_rounded,
            tr('Animasi halus', 'Smooth animation'),
            sub: tr('Lebih mulus, tapi lebih berat dan boros baterai', 'Smoother, but heavier and uses more battery'),
            trailing: Switch(key: const ValueKey('halus'), value: context.watch<Performa>().smooth, onChanged: context.read<Performa>().setSmooth),
          ),
        ]),
        if (s.enabled) ...[
          Heading(tr('Akun teman', 'Friend account')),
          MenuGroup([
            MenuRow(Icons.person_rounded, tr('Nama panggilan', 'Nickname'), sub: s.nickname, onTap: () async {
              final n = await askText(context, title: tr('Nama panggilan', 'Nickname'), initial: s.nickname, max: 20, note: tr('Nama ini yang dilihat teman-temanmu.', 'This is the name your friends see.'));
              if (n != null && n.isNotEmpty) s.rename(n);
            }),
            MenuRow(Icons.person_off_rounded, tr('Hapus akun teman', 'Delete friend account'), sub: tr('Semua teman dan obrolan di HP ini', 'All friends and chats on this phone'), color: AppColors.pink, onTap: () async {
              if (await confirm(context, title: tr('Hapus akun teman?', 'Delete friend account?'), body: tr('Semua teman, pasangan, dan obrolan di HP ini dihapus. Ini tidak bisa dibatalkan.', 'All friends, your partner, and chats on this phone will be deleted. This cannot be undone.'), ok: tr('Hapus', 'Delete'))) await s.disable();
            }),
          ]),
        ],
        Heading(tr('Lainnya', 'Other')),
        MenuGroup([
          MenuRow(Icons.system_update_rounded, tr('Cek pembaruan', 'Check for updates'), sub: u.checking ? tr('Mengecek...', 'Checking...') : tr('Versi $appVersion', 'Version $appVersion'), onTap: () async {
            final ok = await u.check(force: true);
            if (!context.mounted) return;
            toast(context, !ok ? tr('Tidak bisa mengecek. Periksa internet.', 'Could not check. Check your internet.') : u.app != null || u.firmwareFor(d) != null ? tr('Ada pembaruan. Lihat di bagian atas halaman ini.', 'There is an update. See the top of this page.') : tr('Semua sudah versi terbaru.', 'Everything is up to date.'));
          }),
          MenuRow(Icons.info_rounded, tr('Tentang BOTJAH', 'About BOTJAH'), sub: tr('Kode alat, firmware, lisensi', 'Device code, firmware, licenses'), onTap: () => open(tr('Tentang', 'About'), const [_About()])),
        ]),
      ]),
    );
  }
}

bool _notifOk(Notif n) => n.allowed && (!n.instant || n.unlimited);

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
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Terima saat aplikasi ditutup', 'Receive when the app is closed'), style: const TextStyle(fontWeight: FontWeight.w900)),
              Text(tr('Pelukan, pesan, dan suara dari teman dan BOTJAH', 'Hugs, messages, and voice from friends and BOTJAH'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
          ),
          Switch(key: const ValueKey('notif'), value: n.on, onChanged: n.enable),
        ]),
        if (n.on && !n.allowed) fix(tr('Izin notifikasi masih mati.', 'Notification permission is still off.'), tr('Buka', 'Open'), n.openSettings),
        if (n.on) ...[
          const Divider(height: 24, color: AppColors.line),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Terima seketika', 'Receive instantly'), style: const TextStyle(fontWeight: FontWeight.w900)),
                Text(
                  n.instant
                      ? tr('Android mewajibkan satu notifikasi tetap selama ini menyala. BOTJAH di dekatmu juga tetap terhubung.', 'Android requires one permanent notification while this is on. A nearby BOTJAH also stays connected.')
                      : tr('Sekarang dicek kira-kira tiap 15 menit, tanpa notifikasi tetap. Bisa lebih lama saat HP tidur.', 'Now checked about every 15 minutes, without a permanent notification. It can take longer while the phone sleeps.'),
                  style: const TextStyle(fontSize: 13, color: AppColors.ink2),
                ),
              ]),
            ),
            Switch(key: const ValueKey('seketika'), value: n.instant, onChanged: n.setInstant),
          ]),
        ],
        if (n.on && n.instant && !n.unlimited) fix(tr('Supaya tidak telat, izinkan berjalan tanpa batas baterai.', 'To avoid delays, allow running without battery limits.'), tr('Izinkan', 'Allow'), n.askUnlimited),
        if (n.on)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(tr('Di Xiaomi, Oppo, Vivo, atau Realme, nyalakan juga "Mulai otomatis" untuk BOTJAH di pengaturan HP.', 'On Xiaomi, Oppo, Vivo, or Realme, also turn on "Autostart" for BOTJAH in your phone settings.'), style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
          ),
      ]),
    );
  }
}

class _VoiceSettings extends StatefulWidget {
  const _VoiceSettings();
  @override
  State<_VoiceSettings> createState() => _VoiceSettingsState();
}

class _VoiceSettingsState extends State<_VoiceSettings> {
  bool _trying = false;

  Future<void> _try(Talk t) async {
    setState(() => _trying = true);
    final clip = await t.speech.say(tr('Halo! Aku ${t.link.device.name}. Senang bertemu kamu.', 'Hello! I am ${t.link.device.name}. Nice to meet you.'), Lang.code);
    if (!mounted) return;
    setState(() => _trying = false);
    if (clip == null) {
      toast(context, tr('HP ini belum punya suara bahasa Indonesia. Pasang dari pengaturan HP, cari "text-to-speech".', 'This phone has no English voice yet. Install one from your phone settings, search for "text-to-speech".'));
    } else if (!t.link.isConnected) {
      toast(context, tr('Hubungkan BOTJAH dulu.', 'Connect BOTJAH first.'));
    } else {
      await t.link.talk(clip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<Talk>(), ai = context.watch<AiService>();
    return MenuGroup([
      if (t.speech.supported)
        MenuRow(Icons.record_voice_over_rounded, tr('BOTJAH bersuara', 'BOTJAH speaks'),
            sub: t.link.demo ? tr('Jawaban AI diucapkan lewat speaker HP', 'AI answers are spoken through your phone') : tr('Jawaban AI diucapkan lewat speaker BOTJAH', 'AI answers are spoken through BOTJAH\'s speaker'), trailing: Switch(key: const ValueKey('bersuara'), value: t.voice, onChanged: t.setVoice)),
      if (t.speech.supported) MenuRow(Icons.play_circle_rounded, tr('Coba suaranya', 'Try the voice'), sub: _trying ? tr('Menyiapkan...', 'Preparing...') : null, onTap: _trying ? null : () => _try(t)),
      MenuRow(Icons.hearing_rounded, tr('Jawab suara dari telinga kanan', 'Answer the right ear'),
          sub: ai.canHear ? tr('Rekamannya dikirim ke AI, walau halaman chat tertutup', 'The recording is sent to the AI, even when the chat page is closed') : tr('Butuh AI BOTJAH atau Groq', 'Needs BOTJAH AI or Groq'), trailing: Switch(key: const ValueKey('jawab'), value: t.hears, onChanged: t.setHears)),
    ]);
  }
}

class _StatusTile extends StatelessWidget {
  final BotjahLink link;
  const _StatusTile({required this.link});

  @override
  Widget build(BuildContext context) {
    final on = link.isConnected, code = !link.demo && !on && link.ble.needsCode;
    final (label, action) = link.demo
        ? (tr('Pakai alat asli', 'Use a real device'), () => link.forgetDevice())
        : (
            tr('Lepas alat', 'Disconnect'),
            () async {
              if (await confirm(context, title: tr('Lepas BOTJAH ini?', 'Disconnect this BOTJAH?'), body: tr('Kamu bisa menghubungkannya lagi, atau memakai BOTJAH lain. Alarm dan temanmu tetap ada.', 'You can connect it again or use another BOTJAH. Your alarms and friends stay.'), ok: tr('Lepas', 'Disconnect'))) link.forgetDevice();
            }
          );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(
            link.demo ? Icons.smart_toy_rounded : link.viaInternet ? Icons.wifi_rounded : on ? Icons.bluetooth_connected_rounded : Icons.bluetooth_disabled_rounded,
            color: on ? AppColors.teal : AppColors.ink3,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(link.demo ? tr('BOTJAH virtual', 'Virtual BOTJAH') : on ? tr('BOTJAH terhubung', 'BOTJAH connected') : link.ble.pairing ? tr('Menunggu kode', 'Waiting for code') : code ? tr('Perlu kode', 'Code needed') : tr('Tidak terhubung', 'Not connected'),
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink)),
                Text(link.demo ? tr('Berjalan tanpa alat', 'Running without a device') : link.viaInternet ? tr('Lewat internet', 'Over the internet') : on ? tr('Tersambung sendiri saat dekat', 'Connects by itself when nearby') : link.ble.pairing || code ? tr('BOTJAH menampilkan 6 angka di layarnya untuk dimasukkan di HP ini.', 'BOTJAH shows 6 digits on its screen to enter on this phone.') : (link.wifi?.saved ?? 0) > 0 || link.net != null ? tr('Tidak ada Wi-Fi? Ketuk kedua telinga BOTJAH bersamaan saat ia bertanya, supaya pindah ke Bluetooth.', 'No Wi-Fi? Tap both of BOTJAH\'s ears together when it asks, to switch to Bluetooth.') : tr('Dicari terus. Sentuh telinganya bila sedang tidur.', 'Still searching. Touch its ear if it is asleep.'),
                    style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .34),
            child: TextButton(onPressed: action, child: Text(label, textAlign: TextAlign.end, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          ),
        ]),
        if (code) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: link.ble.enterCode, child: Text(tr('Masukkan kode', 'Enter code')))),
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
            _SliderRow(label: tr('Kecerahan', 'Brightness'), value: _brightness, onChanged: (v) {
              setState(() => _brightness = v);
              _link.setLevels(brightness: (v * 100).round());
            }),
            const Divider(height: 16, color: AppColors.line),
            _SliderRow(label: tr('Volume', 'Volume'), value: _volume, onChanged: (v) {
              setState(() => _volume = v);
              _link.setLevels(volume: (v * 100).round());
            }),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 0), child: Text(tr('Bisa juga diatur dari menu di BOTJAH: ketuk kedua telinga bersamaan.', 'You can also set this from BOTJAH\'s menu: tap both ears together.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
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
        for (final (i, t, s) in [
          (Icons.mic_rounded, tr('Tahan telinga kanan', 'Hold the right ear'), tr('Bicara selama ditahan. BOTJAH menjawab, dan obrolannya tersimpan di aplikasi.', 'Talk while holding. BOTJAH answers, and the chat is saved in the app.')),
          (Icons.favorite_rounded, tr('Tahan telinga kiri', 'Hold the left ear'), tr('Kirim pelukan. Bila punya pasangan, langsung sampai ke dia.', 'Send a hug. If you have a partner, it goes straight to them.')),
          (Icons.swipe_rounded, tr('Ketuk kanan atau kiri', 'Tap right or left'), tr('Ganti layar: muka, jam, alarm, status.', 'Change screen: face, clock, alarms, status.')),
          (Icons.menu_rounded, tr('Ketuk keduanya', 'Tap both'), tr('Buka menu di BOTJAH. Ketuk keduanya lagi untuk memilih.', 'Open BOTJAH\'s menu. Tap both again to select.')),
          (Icons.home_rounded, tr('Tahan keduanya', 'Hold both'), tr('Kembali ke muka.', 'Back to the face.')),
          (Icons.alarm_off_rounded, tr('Saat alarm berbunyi', 'When an alarm rings'), tr('Sentuh telinga mana saja untuk mematikannya.', 'Touch either ear to stop it.')),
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
          _InfoRow(tr('Versi aplikasi', 'App version'), appVersion),
          gap,
          _InfoRow('Firmware', link.demo ? 'virtual' : i?.firmware ?? '-'),
          gap,
          _InfoRow(tr('Kode alat', 'Device code'), link.demo ? 'virtual' : i?.code ?? '-'),
          gap,
          const _InfoRow('Board', 'ESP32-C3 Super Mini'),
        ]),
      ),
      const SizedBox(height: 8),
      TextButton(onPressed: () => showLicensePage(context: context, applicationName: 'BOTJAH'), child: Text(tr('Lisensi perangkat lunak', 'Software licenses'))),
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
