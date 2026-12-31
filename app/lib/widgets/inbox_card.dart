import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/inbox.dart';
import '../theme.dart';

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
          const Expanded(child: Text('Pelukan dan suara', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink))),
          if (items.isNotEmpty) TextButton(onPressed: inbox.clear, child: const Text('Hapus', style: TextStyle(fontSize: 12))) else const SizedBox(height: 40),
        ]),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8, right: 8),
            child: Text('Belum ada. Tahan telinga kiri untuk memeluk, tahan telinga kanan sambil bicara untuk mengirim suara.', style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.ink3)),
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
                    '${i.sample && i.voice != null ? ' · contoh suara' : ''}'
                    '${(i.voice?.lost ?? 0) > .03 ? ' · sebagian suara hilang' : ''}',
                    style: const TextStyle(fontSize: 13, color: AppColors.ink3),
                  ),
                ]),
              ),
              if (i.voice != null)
                IconButton(
                  tooltip: 'Putar suara',
                  icon: const Icon(Icons.play_circle_fill_rounded, color: AppColors.teal, size: 30),
                  onPressed: () async {
                    final m = ScaffoldMessenger.of(context);
                    if (!await inbox.play(i.voice!)) m.showSnackBar(const SnackBar(content: Text('Suara tidak bisa diputar di perangkat ini.')));
                  },
                ),
            ]),
          ),
      ]),
    );
  }
}
