import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/ai_chat.dart';
import '../services/ai_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'ai_chat_screen.dart';
import 'couple_screen.dart' show dateLabel;
import '../lang.dart';

/// Dari Beranda. Tanpa riwayat langsung ke obrolan baru, supaya tidak perlu satu ketukan lagi.
void openAiChats(BuildContext context) {
  final ai = context.read<AiService>(), nav = Navigator.of(context);
  nav.push(MaterialPageRoute<void>(builder: (_) => const AiChatsScreen()));
  if (ai.chats.isEmpty) nav.push(MaterialPageRoute<void>(builder: (_) => const AiChatScreen()));
}

String _when(DateTime d) {
  final n = DateTime.now(), days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  String two(int v) => v.toString().padLeft(2, '0');
  return days <= 0 ? '${two(d.hour)}:${two(d.minute)}' : days == 1 ? tr('Kemarin', 'Yesterday') : dateLabel(d);
}

/// Daftar obrolan dengan AI: mulai baru atau lanjutkan yang ada.
class AiChatsScreen extends StatelessWidget {
  const AiChatsScreen({super.key});

  void _open(BuildContext context, AiChat? c) {
    final ai = context.read<AiService>();
    c == null ? ai.newChat() : ai.openChat(c);
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AiChatScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiService>(), chats = ai.chats, name = context.watch<BotjahDevice>().name;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Obrolan', 'Chats')), actions: [
        if (chats.isNotEmpty)
          IconButton(
            tooltip: tr('Hapus semua obrolan', 'Delete all chats'),
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: () async {
              if (await confirm(context, title: tr('Hapus semua obrolan?', 'Delete all chats?'), body: tr('${chats.length} obrolan dengan $name dihapus dari HP ini. Ini tidak bisa dibatalkan.', '${chats.length} chats with $name will be deleted from this phone. This cannot be undone.'), ok: tr('Hapus semua', 'Delete all'))) await ai.deleteAll();
            },
          ),
        const SizedBox(width: 4),
      ]),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: chats.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FilledButton.icon(onPressed: () => _open(context, null), icon: const Icon(Icons.add_comment_rounded, size: 20), label: Text(tr('Obrolan baru', 'New chat'))),
            );
          }
          if (i == chats.length + 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(
                chats.isEmpty ? tr('Belum ada obrolan. Yang kamu tulis nanti tersimpan di sini.', 'No chats yet. What you write will be saved here.') : tr('Riwayat hanya disimpan di HP ini, sampai ${AiChat.maxChats} obrolan dan ${AiChat.maxMsgs} pesan terakhir di tiap obrolan.', 'Chats are only kept on this phone, up to ${AiChat.maxChats} chats and the last ${AiChat.maxMsgs} messages in each.'),
                style: const TextStyle(fontSize: 13, color: AppColors.ink2),
              ),
            );
          }
          final c = chats[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              key: ValueKey('obrolan-${c.id}'),
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
              onTap: () => _open(context, c),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    Text(c.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: AppColors.ink2)),
                    Text(_when(c.at), style: const TextStyle(fontSize: 12, color: AppColors.ink3)),
                  ]),
                ),
                PopupMenuButton<String>(
                  tooltip: tr('Atur obrolan', 'Manage chat'),
                  color: AppColors.card,
                  onSelected: (x) async {
                    if (x == 'name') {
                      final t = await askText(context, title: tr('Ganti judul', 'Rename'), initial: c.title, max: AiChat.maxTitle);
                      if (t != null) ai.renameChat(c, t);
                    } else if (await confirm(context, title: tr('Hapus obrolan ini?', 'Delete this chat?'), body: tr('"${c.title}" dihapus dari HP ini. Ini tidak bisa dibatalkan.', '"${c.title}" will be deleted from this phone. This cannot be undone.'), ok: tr('Hapus', 'Delete'))) {
                      ai.deleteChat(c);
                    }
                  },
                  itemBuilder: (_) => [PopupMenuItem(value: 'name', child: Text(tr('Ganti judul', 'Rename'))), PopupMenuItem(value: 'delete', child: Text(tr('Hapus', 'Delete')))],
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
