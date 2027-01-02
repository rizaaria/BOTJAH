import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/notif.dart';
import '../services/social.dart';
import 'vow_sheet.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';
import 'couple_screen.dart';
import 'friends_screen.dart';
import '../lang.dart';

void openProfile(BuildContext context, Friend f) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => FriendProfileScreen(id: f.id)));

/// true bila jadi dihapus.
Future<bool> askRemoveFriend(BuildContext context, Friend f) async {
  final s = context.read<Social>(), notif = context.read<Notif>(), m = ScaffoldMessenger.of(context), couple = f.couple == CoupleState.active;
  final yes = await confirm(context,
      title: tr('Hapus ${f.name}?', 'Remove ${f.name}?'),
      body: tr('${couple ? 'Kalian tidak lagi berpasangan: level dan jawaban kalian ikut dihapus. ' : ''}Obrolan kalian di HP ini dihapus, dan kamu hilang dari daftar temannya. Untuk berteman lagi, kalian perlu bertukar kode.', '${couple ? 'You will no longer be partners: your level and answers are deleted too. ' : ''}Your chat on this phone is deleted and you disappear from their friend list. To be friends again, you need to exchange codes.'),
      ok: tr('Hapus', 'Remove'));
  if (!yes) return false;
  s.remove(f);
  notif.clear(f.id);
  toastOn(m, tr('${f.name} dihapus dari daftar teman', '${f.name} was removed from your friends'), icon: Icons.person_off_rounded);
  return true;
}

Future<void> askEndCouple(BuildContext context, Friend f) async {
  final s = context.read<Social>(), m = ScaffoldMessenger.of(context);
  if (!await confirm(context, title: tr('Akhiri status pasangan?', 'End partner status?'), body: tr('Level, tanggal jadian, dan jawaban kalian berdua dihapus. Kamu dan ${f.name} tetap berteman.', 'Your shared level, anniversary, and answers will be deleted. You and ${f.name} stay friends.'), ok: tr('Akhiri', 'End'))) return;
  s.endCouple(f);
  toastOn(m, tr('Kamu dan ${f.name} sekarang berteman biasa', 'You and ${f.name} are now just friends'));
}

/// Semua teman menurut abjad, termasuk pasangan.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});
  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final all = context.watch<Social>().friends..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final shown = all.where((f) => f.name.toLowerCase().contains(_find)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Kontak (${all.length})', 'Contacts (${all.length})')), actions: [
        IconButton(tooltip: tr('Tambah teman', 'Add friend'), onPressed: () => showAddFriend(context), icon: const Icon(Icons.person_add_rounded)),
        const SizedBox(width: 4),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: TextField(
            key: const ValueKey('cari-teman'),
            onChanged: (v) => setState(() => _find = v.trim().toLowerCase()),
            decoration: InputDecoration(hintText: tr('Cari nama', 'Search by name'), prefixIcon: const Icon(Icons.search_rounded), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(all.isEmpty ? tr('Belum ada teman.', 'No friends yet.') : tr('Tidak ada teman dengan nama itu.', 'No friend with that name.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2))))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final f = shown[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        key: ValueKey('kontak-${f.name}'),
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                        onTap: () => openProfile(context, f),
                        child: Row(children: [
                          FaceAvatar(mood: f.mood, size: 44, online: f.online),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                              Text('${f.couple == CoupleState.active ? tr('Pasanganmu · ', 'Your partner · ') : ''}${seenLabel(f)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
                            ]),
                          ),
                          IconButton(tooltip: tr('Obrolan dengan ${f.name}', 'Chat with ${f.name}'), icon: const Icon(Icons.chat_bubble_rounded, color: AppColors.accent), onPressed: () => openFriend(context, f)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// Profil satu teman: kabarnya, dan semua pengaturan pertemanan.
class FriendProfileScreen extends StatelessWidget {
  final String id;
  const FriendProfileScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), f = s.friends.where((f) => f.id == id).firstOrNull;
    if (f == null) return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('Teman ini sudah tidak ada di daftarmu.', 'This friend is no longer on your list.'))));
    final (lv, v) = f.bondLevel;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Profil teman', 'Friend profile'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Center(child: IgnorePointer(child: Botjah3D(color: f.color, ears: f.ears, tail: f.tail, hat: f.hat, outfit: f.outfit, mood: MoodType.values[f.mood], size: 180))),
        Text(f.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w900)),
        Text('Level ${f.level} · ${seenLabel(f)}', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(tr('Kedekatan: ${Friend.bondNames[lv - 1]}', 'Closeness: ${Friend.bondNames[lv - 1]}'), style: const TextStyle(fontWeight: FontWeight.w900))),
              Text(lv < 5 ? '${f.bond} / ${Friend.bondLevels[lv]}' : '${f.bond}', style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
            const SizedBox(height: 6),
            Bar(v),
          ]),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: () => openFriend(context, f), icon: const Icon(Icons.chat_bubble_rounded, size: 18), label: Text(tr('Buka obrolan', 'Open chat'))),
        Heading(tr('Pasangan', 'Partner')),
        if (f.couple == CoupleState.asked)
          CoupleAsk(f)
        else
          Panel(
            color: AppColors.pinkBg,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(switch (f.couple) {
                CoupleState.active => tr('Kalian berpasangan sejak ${dateLabel(f.coupleSince ?? DateTime.now())}.', 'You have been partners since ${dateLabel(f.coupleSince ?? DateTime.now())}.'),
                CoupleState.asking => tr('Menunggu ${f.name} menerima ajakanmu.', 'Waiting for ${f.name} to accept.'),
                _ => s.partner == null ? tr('Ajak ${f.name} jadi pasanganmu. Berlaku setelah dia menerima.', 'Invite ${f.name} to be your partner. It starts once they accept.') : tr('Kamu masih berpasangan dengan ${s.partner!.name}.', 'You are still partners with ${s.partner!.name}.'),
              }),
              if (f.couple != CoupleState.none || s.partner == null) const SizedBox(height: 10),
              if (f.couple == CoupleState.active)
                OutlinedButton.icon(onPressed: () => askEndCouple(context, f), icon: const Icon(Icons.heart_broken_rounded, size: 18), label: Text(tr('Akhiri status pasangan', 'End partner status')))
              else if (f.couple == CoupleState.asking)
                OutlinedButton(onPressed: () => s.endCouple(f), child: Text(tr('Batalkan ajakan', 'Cancel invitation')))
              else if (s.partner == null)
                FilledButton(style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white), onPressed: () => showVow(context, f), child: Text(tr('Ajak jadi pasangan', 'Invite as partner'))),
            ]),
          ),
        const SizedBox(height: 22),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppColors.pink),
          onPressed: () async {
            final nav = Navigator.of(context);
            if (await askRemoveFriend(context, f)) nav.popUntil((r) => r.isFirst);
          },
          icon: const Icon(Icons.person_remove_rounded, size: 20),
          label: Text(tr('Hapus teman', 'Remove friend')),
        ),
      ]),
    );
  }
}
