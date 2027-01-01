import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/inbox.dart';
import '../theme.dart';
import '../lang.dart';

/// Pelukan dan suara yang datang dari alat.
class InboxCard extends StatelessWidget {
  const InboxCard({super.key});

  @override
  Widget build(BuildContext context) {
    final inbox = context.watch<Inbox>();
    final items = inbox.items.take(5).toList();
    String two(int v) => v.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr('Pelukan dan suara', 'Hugs and voice'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink))),
          if (items.isNotEmpty) TextButton(onPressed: inbox.clear, child: Text(tr('Hapus', 'Delete'), style: const TextStyle(fontSize: 12))) else const SizedBox(height: 40),
        ]),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8, right: 8),
            child: Text(tr('Belum ada. Tahan telinga kiri untuk memeluk, tahan telinga kanan sambil bicara untuk mengirim suara.', 'Nothing yet. Hold the left ear to hug, hold the right ear while talking to send voice.'), style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.ink3)),
          ),
        for (final i in items)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Icon(i.voice != null ? Icons.graphic_eq_rounded : Icons.favorite_rounded, size: 20, color: i.voice != null ? AppColors.teal : AppColors.pink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(
                    '${two(i.time.hour)}:${two(i.time.minute)}'
                    '${i.sample && i.voice != null ? tr(' · contoh suara', ' · sample voice') : ''}'
                    '${(i.voice?.lost ?? 0) > .03 ? tr(' · sebagian suara hilang', ' · some voice is missing') : ''}',
                    style: const TextStyle(fontSize: 13, color: AppColors.ink3),
                  ),
                ]),
              ),
              if (i.voice != null)
                IconButton(
                  tooltip: tr('Putar suara', 'Play voice'),
                  icon: const Icon(Icons.play_circle_fill_rounded, color: AppColors.teal, size: 30),
                  onPressed: () async {
                    final m = ScaffoldMessenger.of(context);
                    if (!await inbox.play(i.voice!)) m.showSnackBar(SnackBar(content: Text(tr('Suara tidak bisa diputar di perangkat ini.', 'Voice cannot be played on this device.'))));
                  },
                ),
            ]),
          ),
      ]),
    );
  }
}
