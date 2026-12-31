import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/notif.dart';
import '../services/social.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';
import 'couple_screen.dart';
import 'friends_screen.dart';

void openProfile(BuildContext context, Friend f) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => FriendProfileScreen(id: f.id)));

/// true bila jadi dihapus.
Future<bool> askRemoveFriend(BuildContext context, Friend f) async {
  final s = context.read<Social>(), notif = context.read<Notif>(), m = ScaffoldMessenger.of(context), couple = f.couple == CoupleState.active;
  final yes = await confirm(context,
      title: 'Hapus ${f.name}?',
      body: '${couple ? 'Kalian tidak lagi berpasangan: level dan jawaban kalian ikut dihapus. ' : ''}Obrolan kalian di HP ini dihapus, dan kamu hilang dari daftar temannya. Untuk berteman lagi, kalian perlu bertukar kode.',
      ok: 'Hapus');
  if (!yes) return false;
  s.remove(f);
  notif.clear(f.id);
  toastOn(m, '${f.name} dihapus dari daftar teman', icon: Icons.person_off_rounded);
  return true;
}

Future<void> askEndCouple(BuildContext context, Friend f) async {
  final s = context.read<Social>(), m = ScaffoldMessenger.of(context);
  if (!await confirm(context, title: 'Akhiri status pasangan?', body: 'Level, tanggal jadian, dan jawaban kalian berdua dihapus. Kamu dan ${f.name} tetap berteman.', ok: 'Akhiri')) return;
  s.endCouple(f);
  toastOn(m, 'Kamu dan ${f.name} sekarang berteman biasa');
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
      appBar: AppBar(title: Text('Kontak (${all.length})'), actions: [
        IconButton(tooltip: 'Tambah teman', onPressed: () => showAddFriend(context), icon: const Icon(Icons.person_add_rounded)),
        const SizedBox(width: 4),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: TextField(
            key: const ValueKey('cari-teman'),
            onChanged: (v) => setState(() => _find = v.trim().toLowerCase()),
            decoration: const InputDecoration(hintText: 'Cari nama', prefixIcon: Icon(Icons.search_rounded), contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(all.isEmpty ? 'Belum ada teman.' : 'Tidak ada teman dengan nama itu.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2))))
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
                              Text('${f.couple == CoupleState.active ? 'Pasanganmu · ' : ''}${seenLabel(f)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
                            ]),
                          ),
                          IconButton(tooltip: 'Obrolan dengan ${f.name}', icon: const Icon(Icons.chat_bubble_rounded, color: AppColors.accent), onPressed: () => openFriend(context, f)),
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
    if (f == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Teman ini sudah tidak ada di daftarmu.')));
    final (lv, v) = f.bondLevel;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil teman')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Center(child: IgnorePointer(child: Botjah3D(color: f.color, ears: f.ears, tail: f.tail, mood: MoodType.values[f.mood], size: 180))),
        Text(f.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w900)),
        Text('Level ${f.level} · ${seenLabel(f)}', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Kedekatan: ${Friend.bondNames[lv - 1]}', style: const TextStyle(fontWeight: FontWeight.w900))),
              Text(lv < 5 ? '${f.bond} / ${Friend.bondLevels[lv]}' : '${f.bond}', style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
            const SizedBox(height: 6),
            Bar(v),
          ]),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: () => openFriend(context, f), icon: const Icon(Icons.chat_bubble_rounded, size: 18), label: const Text('Buka obrolan')),
        const Heading('Pasangan'),
        if (f.couple == CoupleState.asked)
          CoupleAsk(f)
        else
          Panel(
            color: AppColors.pinkBg,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(switch (f.couple) {
                CoupleState.active => 'Kalian berpasangan sejak ${dateLabel(f.coupleSince ?? DateTime.now())}.',
                CoupleState.asking => 'Menunggu ${f.name} menerima ajakanmu.',
                _ => s.partner == null ? 'Ajak ${f.name} jadi pasanganmu. Berlaku setelah dia menerima.' : 'Kamu masih berpasangan dengan ${s.partner!.name}.',
              }),
              if (f.couple != CoupleState.none || s.partner == null) const SizedBox(height: 10),
              if (f.couple == CoupleState.active)
                OutlinedButton.icon(onPressed: () => askEndCouple(context, f), icon: const Icon(Icons.heart_broken_rounded, size: 18), label: const Text('Akhiri status pasangan'))
              else if (f.couple == CoupleState.asking)
                OutlinedButton(onPressed: () => s.endCouple(f), child: const Text('Batalkan ajakan'))
              else if (s.partner == null)
                FilledButton(style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white), onPressed: () => askToBeCouple(context, f), child: const Text('Ajak jadi pasangan')),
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
          label: const Text('Hapus teman'),
        ),
      ]),
    );
  }
}
