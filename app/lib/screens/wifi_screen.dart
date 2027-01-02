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
      WifiState.standby => tr('${l.wifi!.name} tersimpan. Sekarang memakai Bluetooth', '${l.wifi!.name} is saved. Now using Bluetooth'),
      WifiState.noMemory => tr('Wi-Fi alat gagal menyala', 'The device could not start Wi-Fi'),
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
              tr('Hanya satu yang menyala. Bawaannya Wi-Fi, jadi BOTJAH bisa dijangkau walau HP-mu jauh. Kalau Wi-Fi tidak ada, BOTJAH bertanya di layarnya: ketuk kedua telinga bersamaan untuk pindah ke Bluetooth.', 'Only one is on at a time. Wi-Fi is the default, so BOTJAH can be reached even when your phone is far away. Without Wi-Fi, BOTJAH asks on its screen: tap both ears together to switch to Bluetooth.'),
              style: soft,
            ),
            if (l.demo) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('Ini contoh untuk BOTJAH virtual. Tidak ada Wi-Fi yang benar-benar disambungkan.', 'This is a demo for the virtual BOTJAH. No real Wi-Fi is connected.'), style: soft)),
          ]),
        ),
        const SizedBox(height: 12),
        if (l.canUseBluetooth || l.canUseWifi) ...[
          OutlinedButton.icon(
            onPressed: () => l.useRadio(wifi: l.canUseWifi),
            icon: Icon(l.canUseWifi ? Icons.wifi_rounded : Icons.bluetooth_rounded),
            label: Text(l.canUseWifi ? tr('Pakai Wi-Fi', 'Use Wi-Fi') : tr('Pakai Bluetooth', 'Use Bluetooth')),
          ),
          const SizedBox(height: 12),
        ],
        if (!can)
          Panel(color: AppColors.amberBg, child: Text(l.canUseBluetooth ? tr('Untuk mengganti Wi-Fi, pakai Bluetooth dulu dan dekatkan HP.', 'To change the Wi-Fi, use Bluetooth first and keep your phone close.') : tr('Wi-Fi diatur lewat Bluetooth. Di BOTJAH: ketuk kedua telinga, geser ke Koneksi, lalu ketuk keduanya lagi. Butuh firmware 4.8 ke atas.', 'Wi-Fi is set up over Bluetooth. On BOTJAH: tap both ears, go to Connection, then tap both again. Needs firmware 4.8 or newer.')))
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
