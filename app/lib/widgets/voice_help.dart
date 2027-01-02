import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../services/botjah_link.dart';
import '../services/talk.dart';
import 'ui.dart';

/// Ucapkan di speaker HP. Bila HP belum punya suaranya, pemasangannya langsung dibuka dari sini.
Future<void> sayOnPhone(BuildContext context, String text, {bool device = false}) async {
  final t = context.read<Talk>(), link = context.read<BotjahLink>();
  final clip = await t.speech.say(text, Lang.code);
  if (!context.mounted) return;
  if (clip != null) {
    final ok = await link.inbox.play(clip);
    if (!ok && context.mounted) toast(context, tr('Suaranya tidak bisa diputar di HP ini.', 'This phone could not play the voice.'));
    if (device && link.isConnected && !link.demo) await link.talk(clip);
    return;
  }
  final go = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr('Pasang suara dulu', 'Install a voice first')),
      content: Text(tr('HP ini belum punya suara bahasa Indonesia. Pasang suara gratis dari Google: pilih Bahasa Indonesia, tunggu unduhannya selesai, lalu kembali ke sini dan coba lagi.', 'This phone has no English voice yet. Install the free one from Google: choose English, wait for the download, then come back and try again.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Nanti', 'Later'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Pasang', 'Install'))),
      ],
    ),
  );
  if (go == true && !await t.speech.install() && context.mounted) toast(context, tr('Halaman pemasangan tidak bisa dibuka. Cari "Speech Services by Google" di Play Store.', 'Could not open the installer. Search for "Speech Services by Google" in the Play Store.'));
}
