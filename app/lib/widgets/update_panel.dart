import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/ble_service.dart';
import '../services/botjah_link.dart';
import '../services/notif.dart';
import '../services/updates.dart';
import '../theme.dart';
import 'ui.dart';
import '../lang.dart';

/// Hanya tampil bila ada aplikasi atau firmware baru.
class UpdatePanel extends StatelessWidget {
  const UpdatePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Updates>(), app = u.app, fw = u.firmwareFor(context.watch<BotjahDevice>()), ble = context.watch<BleService>(), link = context.watch<BotjahLink>();
    if (app == null && fw == null && u.result == null && u.progress == null) return const SizedBox.shrink();

    Widget item(IconData i, String title, String note, Widget? action) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, color: AppColors.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
              if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
              if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
            ]),
          ),
        ]);

    Future<void> download() async {
      if (await context.read<Notif>().openLink(Updates.apk)) return;
      await Clipboard.setData(const ClipboardData(text: Updates.apk));
      if (context.mounted) toast(context, tr('Tautan unduhan disalin. Tempel di browser.', 'Download link copied. Paste it in your browser.'));
    }

    Future<void> install() async {
      if (!await confirm(context, title: tr('Pasang firmware ${fw!.version}?', 'Install firmware ${fw.version}?'), body: tr('Butuh beberapa menit. Biarkan aplikasi terbuka dan BOTJAH di dekat HP. Bila gagal, versi lama tetap dipakai.', 'This takes a few minutes. Keep the app open and BOTJAH near your phone. If it fails, the old version stays.'), ok: tr('Pasang', 'Install'))) return;
      if (context.mounted) await context.read<Updates>().install(ble, fw);
    }

    final p = u.progress;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Heading(tr('Pembaruan', 'Updates')),
      if (app != null)
        Panel(
          color: AppColors.sunBg,
          child: item(Icons.system_update_rounded, tr('Aplikasi ${app.version}', 'App ${app.version}'), app.note, FilledButton(onPressed: download, child: Text(tr('Unduh', 'Download')))),
        ),
      if (app != null && (fw != null || u.result != null || p != null)) const SizedBox(height: 8),
      if (p != null)
        Panel(
          color: AppColors.sunBg,
          child: item(
            Icons.memory_rounded,
            p == 0 ? tr('Menyiapkan firmware', 'Preparing firmware') : tr('Mengirim firmware ${(p * 100).floor()}%', 'Sending firmware ${(p * 100).floor()}%'),
            tr('Jangan tutup aplikasi dan jangan jauhkan BOTJAH.', 'Do not close the app or move BOTJAH away.'),
            Bar(p, height: 10),
          ),
        )
      else if (fw != null || u.result != null)
        Panel(
          color: AppColors.sunBg,
          child: item(
            u.result != null && !u.failed ? Icons.check_circle_rounded : Icons.memory_rounded,
            fw == null || u.result != null && !u.failed ? tr('Firmware BOTJAH', 'BOTJAH firmware') : 'Firmware ${fw.version}',
            u.result ?? (ble.isConnected && !ble.canUpdate ? tr('Firmware di alatmu belum bisa diperbarui lewat Bluetooth. Pasang sekali lewat kabel USB.', 'The firmware on your device cannot be updated over Bluetooth yet. Install it once over USB.') : fw!.note),
            fw == null || u.result != null && !u.failed
                ? null
                : link.canUseBluetooth && !ble.isConnected
                    ? FilledButton(onPressed: () => link.useRadio(wifi: false), child: Text(tr('Pakai Bluetooth dulu', 'Use Bluetooth first')))
                    : FilledButton(onPressed: ble.canUpdate ? install : null, child: Text(ble.isConnected ? tr('Pasang', 'Install') : tr('Hubungkan BOTJAH dulu', 'Connect BOTJAH first'))),
          ),
        ),
    ]);
  }
}
