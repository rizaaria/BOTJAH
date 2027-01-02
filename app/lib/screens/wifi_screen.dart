import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../services/ble_types.dart';
import '../services/botjah_link.dart';
import '../theme.dart';
import '../widgets/ui.dart';

String wifiLabel(BotjahLink l) => switch (l.wifi?.state) {
      null => l.viaInternet ? tr('Tersambung lewat internet', 'Connected over the internet') : tr('Belum diatur', 'Not set up'),
      WifiState.none => tr('Belum diatur', 'Not set up'),
      WifiState.searching => tr('Mencari ${l.wifi!.name}', 'Looking for ${l.wifi!.name}'),
      WifiState.joined => tr('Tersambung ke ${l.wifi!.name}, menunggu internet', 'Connected to ${l.wifi!.name}, waiting for internet'),
      WifiState.online => tr('Online lewat ${l.wifi!.name}', 'Online via ${l.wifi!.name}'),
      WifiState.badPassword => tr('Sandi ${l.wifi!.name} salah', 'Wrong password for ${l.wifi!.name}'),
      WifiState.noMemory => tr('Memori alat tidak cukup, tetap memakai Bluetooth', 'Not enough device memory, staying on Bluetooth'),
    };

/// Mendaftarkan Wi-Fi rumah ke BOTJAH. Datanya dikirim lewat Bluetooth.
class WifiScreen extends StatelessWidget {
  const WifiScreen({super.key});

  Future<void> _join(BuildContext context, String name, bool locked) async {
    final l = context.read<BotjahLink>();
    var pass = '';
    if (locked) {
      final p = await showDialog<String>(context: context, builder: (_) => _Password(name));
      if (p == null || !context.mounted) return;
      pass = p;
    }
    final ok = await l.joinWifi(name, pass);
    if (context.mounted && !ok) toast(context, tr('Belum terkirim. Dekatkan BOTJAH, lalu coba lagi.', 'Not sent. Bring BOTJAH closer and try again.'));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<BotjahLink>(), w = l.wifi, can = l.canSetWifi, saved = (w?.saved ?? 0) > 0;
    final (icon, color) = switch (w?.state) { WifiState.online => (Icons.wifi_rounded, AppColors.ok), WifiState.badPassword || WifiState.noMemory => (Icons.wifi_off_rounded, AppColors.pink), WifiState.searching || WifiState.joined => (Icons.wifi_find_rounded, AppColors.amber), _ => (Icons.wifi_rounded, AppColors.ink3) };
    const soft = TextStyle(fontSize: 13, color: AppColors.ink2);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Wi-Fi BOTJAH', 'BOTJAH Wi-Fi'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(child: Text(wifiLabel(l), style: const TextStyle(fontWeight: FontWeight.w900))),
            ]),
            const SizedBox(height: 8),
            Text(
              tr('Di tempat yang Wi-Fi-nya terdaftar, BOTJAH memakai internet dan bisa dijangkau walau HP-mu jauh. Di luar itu ia memakai Bluetooth.', 'Where its Wi-Fi is saved, BOTJAH uses the internet and can be reached even when your phone is far away. Elsewhere it uses Bluetooth.'),
              style: soft,
            ),
            if (l.demo) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('Ini contoh untuk BOTJAH virtual. Tidak ada Wi-Fi yang benar-benar disambungkan.', 'This is a demo for the virtual BOTJAH. No real Wi-Fi is connected.'), style: soft)),
          ]),
        ),
        const SizedBox(height: 12),
        if (!can)
          Panel(color: AppColors.amberBg, child: Text(l.viaInternet ? tr('Untuk mengganti Wi-Fi, dekatkan HP supaya tersambung lewat Bluetooth.', 'To change the Wi-Fi, bring your phone close so it connects over Bluetooth.') : tr('Dekatkan BOTJAH supaya tersambung lewat Bluetooth. Fitur ini butuh firmware 4.8 ke atas.', 'Bring BOTJAH close so it connects over Bluetooth. This needs firmware 4.8 or newer.')))
        else ...[
          FilledButton.icon(
            onPressed: l.scanning ? null : l.scanWifi,
            icon: l.scanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search_rounded),
            label: Text(l.scanning ? tr('Mencari...', 'Searching...') : tr('Cari Wi-Fi', 'Find Wi-Fi')),
          ),
          if (l.networks.isNotEmpty) ...[
            const SizedBox(height: 12),
            MenuGroup([
              for (final n in l.networks)
                MenuRow(n.rssi > -60 ? Icons.wifi_rounded : n.rssi > -75 ? Icons.wifi_2_bar_rounded : Icons.wifi_1_bar_rounded, n.name, sub: n.locked ? null : tr('Tanpa sandi', 'No password'), trailing: n.locked ? const Icon(Icons.lock_rounded, size: 18, color: AppColors.ink3) : null, onTap: () => _join(context, n.name, n.locked)),
            ]),
          ],
          TextButton(
            onPressed: () async {
              final n = await askText(context, title: tr('Nama Wi-Fi', 'Wi-Fi name'), max: 32, ok: tr('Lanjut', 'Next'));
              if (n != null && n.isNotEmpty && context.mounted) await _join(context, n, true);
            },
            child: Text(tr('Ketik nama Wi-Fi sendiri', 'Type a Wi-Fi name')),
          ),
          if (saved)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.pink),
              onPressed: () async {
                if (await confirm(context, title: tr('Hapus semua Wi-Fi?', 'Remove all Wi-Fi?'), body: tr('BOTJAH hanya memakai Bluetooth sampai Wi-Fi didaftarkan lagi.', 'BOTJAH uses only Bluetooth until Wi-Fi is set up again.'), ok: tr('Hapus', 'Remove'))) await l.forgetWifi();
              },
              child: Text(tr('Hapus semua Wi-Fi tersimpan (${w!.saved})', 'Remove all saved Wi-Fi (${w.saved})')),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text(
            tr('Hanya Wi-Fi 2,4 GHz. BOTJAH mengingat sampai 3 Wi-Fi. Sandinya disimpan di alat, jadi hapus dulu sebelum alatnya diberikan ke orang lain. Wi-Fi membuat baterai lebih cepat habis.', 'Only 2.4 GHz Wi-Fi. BOTJAH remembers up to 3 networks. The password is stored on the device, so remove it before giving the device away. Wi-Fi drains the battery faster.'),
            style: soft,
          ),
        ),
      ]),
    );
  }
}

class _Password extends StatefulWidget {
  final String name;
  const _Password(this.name);
  @override
  State<_Password> createState() => _PasswordState();
}

class _PasswordState extends State<_Password> {
  final _c = TextEditingController();
  bool _show = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        content: TextField(
          key: const ValueKey('sandi-wifi'),
          controller: _c,
          autofocus: true,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 63,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr('Sandi Wi-Fi', 'Wi-Fi password'), helperText: tr('Kosongkan bila tanpa sandi', 'Leave empty if there is none'), counterText: '', suffixIcon: IconButton(tooltip: tr('Lihat sandi', 'Show password'), icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded), onPressed: () => setState(() => _show = !_show))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Batal', 'Cancel'))),
          TextButton(onPressed: _c.text.isEmpty || _c.text.length >= 8 ? () => Navigator.pop(context, _c.text) : null, child: Text(tr('Sambungkan', 'Connect'))),
        ],
      );
}
