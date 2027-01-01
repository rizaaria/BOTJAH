import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/ble_service.dart';
import '../services/notif.dart';
import '../services/social.dart';
import '../theme.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/ui.dart';
import 'contacts_screen.dart';
import 'couple_screen.dart';
import 'friend_chat_screen.dart';
import '../lang.dart';

String seenLabel(Friend f) {
  if (f.bot) return tr('Teman latihan', 'Practice friend');
  if (f.online) return tr('Sedang aktif', 'Active now');
  final s = f.lastSeen;
  if (s == null) return tr('Belum pernah terlihat', 'Never seen yet');
  final d = DateTime.now().difference(s);
  return tr('Aktif ${d.inMinutes < 60 ? '${d.inMinutes} menit' : d.inHours < 24 ? '${d.inHours} jam' : '${d.inDays} hari'} lalu', 'Active ${d.inMinutes < 60 ? '${d.inMinutes} min' : d.inHours < 24 ? '${d.inHours} h' : '${d.inDays} d'} ago');
}

void openFriend(BuildContext context, Friend f) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => FriendChatScreen(id: f.id)));

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Teman', 'Friends')), actions: [
        if (s.enabled) ...[
          Pill(s.online ? tr('Tersambung', 'Connected') : tr('Menyambung...', 'Connecting...'), icon: s.online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, color: s.online ? AppColors.ok : AppColors.amber, back: s.online ? AppColors.okBg : AppColors.amberBg),
          const SizedBox(width: 16),
        ],
      ]),
      body: s.enabled ? const _FriendsBody() : const _Intro(),
    );
  }
}

class _Intro extends StatefulWidget {
  const _Intro();
  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final n = context.read<Notif>();
      await context.read<Social>().enable(_name.text);
      await n.offer();
    } on SocialException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Container(
          height: 190,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFBFD2), Color(0xFFFFEAF0)])),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              Botjah3D(color: 'krem', mood: MoodType.happy, size: 170, floor: Color(0xFFF097B3)),
              Botjah3D(color: 'abu', ears: 'beruang', tail: 'beruang', mood: MoodType.love, size: 170, floor: Color(0xFFF097B3)),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Sambungkan BOTJAH-mu dengan teman', 'Connect your BOTJAH with friends'), style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(tr('Kirim pelukan, pesan, dan suara yang langsung muncul di BOTJAH mereka. Tidak perlu email atau nomor HP.', 'Send hugs, messages, and voice that appear right on their BOTJAH. No email or phone number needed.'), style: const TextStyle(color: AppColors.ink2)),
        const SizedBox(height: 18),
        TextField(key: const ValueKey('nama-panggilan'), controller: _name, maxLength: 20, textInputAction: TextInputAction.done, onSubmitted: (_) => _start(), decoration: InputDecoration(labelText: tr('Nama panggilanmu', 'Your nickname'), errorText: _error)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _start, child: Text(_busy ? tr('Menyiapkan...', 'Getting ready...') : tr('Aktifkan', 'Turn on'))),
        const SizedBox(height: 18),
        const _PrivacyNote(),
      ]);
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_rounded, size: 18, color: AppColors.ok),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            tr('Isi kiriman dienkripsi dan hanya bisa dibaca temanmu. Kiriman lewat server umum untuk uji coba, yang bisa melihat waktu kirimnya tapi tidak isinya.', 'Everything you send is encrypted and only your friend can read it. It travels through a public test server, which can see when you send but not what.'),
            style: const TextStyle(fontSize: 13, color: AppColors.ink2),
          ),
        ),
      ]);
}

/// Yang punya pasangan melihat dua bagian: Pasangan dan Teman.
class _FriendsBody extends StatefulWidget {
  const _FriendsBody();
  @override
  State<_FriendsBody> createState() => _FriendsBodyState();
}

class _FriendsBodyState extends State<_FriendsBody> {
  int _part = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), partner = s.partner, others = s.friends.where((f) => f != partner).toList();
    final couple = partner != null && _part == 0, news = others.fold(0, (n, f) => n + f.unread);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      for (final f in s.requests) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Request(f)),
      for (final f in s.friends.where((f) => f.couple == CoupleState.asked)) Padding(padding: const EdgeInsets.only(bottom: 10), child: CoupleAsk(f)),
      if (partner != null) ...[
        Segments([tr('Pasangan', 'Partner'), news == 0 ? tr('Teman', 'Friends') : tr('Teman ($news baru)', 'Friends ($news new)')], _part, (i) => setState(() => _part = i), wide: true),
        const SizedBox(height: 12),
      ],
      if (couple) CoupleCard(partner),
      if (!couple) ...[
      Heading(partner == null ? tr('Temanmu', 'Your friends') : tr('Teman lain', 'Other friends'), trailing: FilledButton.icon(onPressed: () => showAddFriend(context), icon: const Icon(Icons.person_add_rounded, size: 18), label: Text(tr('Tambah', 'Add')))),
      if (s.friends.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ContactsScreen())),
            icon: const Icon(Icons.contacts_rounded, size: 18),
            label: Text(tr('Kontak teman (${s.friends.length})', 'Contacts (${s.friends.length})')),
          ),
        ),
      if (others.isEmpty)
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(partner == null ? tr('Belum ada teman', 'No friends yet') : tr('Belum ada teman lain', 'No other friends yet'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(tr('Bagikan kodemu, atau masukkan kode dari teman lewat tombol Tambah.', 'Share your code, or enter a friend\'s code with the Add button.'), style: const TextStyle(color: AppColors.ink2)),
            if (!s.friends.any((f) => f.bot)) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: s.addPractice, child: Text(tr('Coba dulu dengan teman latihan', 'Try with a practice friend'))),
            ],
          ]),
        ),
      for (final f in others) Padding(padding: const EdgeInsets.only(bottom: 8), child: _FriendTile(f)),
      for (final i in s.joining)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(children: [
              const Icon(Icons.hourglass_top_rounded, color: AppColors.amber),
              const SizedBox(width: 14),
              Expanded(child: Text(tr('Menunggu ${Social.pretty(i.code)} menerimamu', 'Waiting for ${Social.pretty(i.code)} to accept'), style: const TextStyle(fontWeight: FontWeight.w700))),
              TextButton(onPressed: () => s.cancelJoin(i), child: Text(tr('Batal', 'Cancel'))),
            ]),
          ),
        ),
      if (partner == null && s.friends.isNotEmpty) ...[
        Heading(tr('Pasangan', 'Partner')),
        Panel(
          color: AppColors.pinkBg,
          child: Row(children: [
            const Icon(Icons.favorite_rounded, color: AppColors.pink, size: 28),
            const SizedBox(width: 14),
            Expanded(child: Text(tr('Pilih satu teman jadi pasangan. Pelukan dari telinga kiri BOTJAH-mu langsung sampai ke dia.', 'Choose one friend as your partner. Hugs from your BOTJAH\'s left ear go straight to them.'))),
            const SizedBox(width: 8),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white), onPressed: () => _pickPartner(context), child: Text(tr('Pilih', 'Choose'))),
          ]),
        ),
      ],
      ],
      const SizedBox(height: 18),
      const _PrivacyNote(),
    ]);
  }

  Future<void> _pickPartner(BuildContext context) async {
    final s = context.read<Social>();
    final f = await showModalBottomSheet<Friend>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), children: [
          Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text(tr('Siapa pasanganmu?', 'Who is your partner?'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
          for (final f in s.friends)
            ListTile(
              leading: FaceAvatar(mood: f.mood, size: 44),
              title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text(f.couple == CoupleState.asking ? tr('Menunggu jawabannya', 'Waiting for their answer') : seenLabel(f)),
              enabled: f.couple != CoupleState.asking,
              onTap: () => Navigator.pop(c, f),
            ),
        ]),
      ),
    );
    if (f != null && context.mounted) askToBeCouple(context, f);
  }
}

void askToBeCouple(BuildContext context, Friend f) {
  try {
    context.read<Social>().askCouple(f);
    toast(context, tr('Permintaan dikirim ke ${f.name}. Berlaku setelah dia menerima.', 'Request sent to ${f.name}. It starts once they accept.'), icon: Icons.favorite_rounded);
  } on SocialException catch (e) {
    toast(context, e.message);
  }
}

class _Request extends StatelessWidget {
  final Friend f;
  const _Request(this.f);
  @override
  Widget build(BuildContext context) {
    final s = context.read<Social>();
    return Panel(
      color: AppColors.sunBg,
      child: Column(children: [
        Row(children: [
          FaceAvatar(mood: f.mood),
          const SizedBox(width: 12),
          Expanded(child: Text(tr('${f.name} ingin berteman', '${f.name} wants to be friends'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => s.reject(f), child: Text(tr('Tolak', 'Decline')))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: () async {
                final m = ScaffoldMessenger.of(context);
                try {
                  await s.accept(f);
                } on SocialException catch (e) {
                  toastOn(m, e.message);
                }
              },
              child: Text(tr('Terima', 'Accept')),
            ),
          ),
        ]),
      ]),
    );
  }
}

class CoupleAsk extends StatelessWidget {
  final Friend f;
  const CoupleAsk(this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<Social>();
    return Panel(
      color: AppColors.pinkBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('${f.name} ingin jadi pasanganmu', '${f.name} wants to be your partner'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => s.endCouple(f), child: Text(tr('Belum dulu', 'Not now')))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white),
              onPressed: () {
                try {
                  s.acceptCouple(f);
                } on SocialException catch (e) {
                  toast(context, e.message);
                }
              },
              child: Text(tr('Terima', 'Accept')),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _FriendTile extends StatelessWidget {
  final Friend f;
  const _FriendTile(this.f);
  @override
  Widget build(BuildContext context) {
    final (lv, _) = f.bondLevel;
    return Panel(
      key: ValueKey('teman-${f.name}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: () => openFriend(context, f),
      child: Row(children: [
        FaceAvatar(mood: f.mood, online: f.online),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text('${Friend.bondNames[lv - 1]} · ${seenLabel(f)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          ]),
        ),
        if (f.unread > 0) Badge.count(count: f.unread, backgroundColor: AppColors.pink),
        IconButton(
          tooltip: tr('Peluk ${f.name}', 'Hug ${f.name}'),
          icon: const Icon(Icons.favorite_rounded, color: AppColors.pink),
          onPressed: () {
            context.read<Social>().sendAction(f, 'hug');
            toast(context, tr('Pelukan untuk ${f.name}', 'Hug for ${f.name}'), icon: Icons.favorite_rounded);
          },
        ),
        PopupMenuButton<String>(
          tooltip: tr('Atur ${f.name}', 'Manage ${f.name}'),
          color: AppColors.card,
          onSelected: (x) => x == 'profile' ? openProfile(context, f) : askRemoveFriend(context, f),
          itemBuilder: (_) => [PopupMenuItem(value: 'profile', child: Text(tr('Lihat profil', 'View profile'))), PopupMenuItem(value: 'remove', child: Text(tr('Hapus teman', 'Remove friend')))],
        ),
      ]),
    );
  }
}

class CoupleCard extends StatelessWidget {
  final Friend f;
  const CoupleCard(this.f, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), d = context.watch<BotjahDevice>();
    final (lv, v) = f.loveLevel;
    final days = f.coupleSince == null ? 1 : Social.daysSince(f.coupleSince!);
    final (mine, theirs) = f.answers[s.questionDay] ?? (null, null);
    void act(String k, String t) {
      s.sendAction(f, k);
      toast(context, t, icon: Icons.favorite_rounded);
    }

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFB3CA), Color(0xFFFFE4EC)])),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
          onTap: () => openFriend(context, f),
          child: LayoutBuilder(builder: (_, c) {
            final w = (c.maxWidth / 2).clamp(100.0, 180.0);
            const floor = Color(0xFFF097B3);
            return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IgnorePointer(child: Botjah3D(color: d.bodyColor, ears: d.ears, tail: d.tail, mood: d.mood, size: w, floor: floor)),
              IgnorePointer(child: Botjah3D(color: f.color, ears: f.ears, tail: f.tail, mood: MoodType.values[f.mood], size: w, floor: floor)),
            ]);
          }),
        ),
        Text('${s.nickname} & ${f.name}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w900)),
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.ink),
            onPressed: () => editSince(context, f),
            icon: const Icon(Icons.edit_calendar_rounded, size: 18),
            label: Text(tr('Hari ke-$days bersama', 'Day $days together'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
          ),
        ),
        Text(seenLabel(f), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Row(children: [
          for (final (i, (k, icon, t, say)) in [
            ('hug', Icons.favorite_rounded, tr('Peluk', 'Hug'), tr('Pelukan terkirim', 'Hug sent')),
            ('pinch', Icons.back_hand_rounded, tr('Cubit', 'Pinch'), tr('Cubitan terkirim', 'Pinch sent')),
            ('miss', Icons.nights_stay_rounded, tr('Kangen', 'Miss you'), tr('${f.name} akan tahu kamu kangen', '${f.name} will know you miss them')),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Panel(
                onTap: () => act(k, say),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(children: [Icon(icon, color: AppColors.pink), const SizedBox(height: 2), Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.pink))]),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Level $lv · ${Friend.loveNames[lv - 1]}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900))),
              Text(lv < 5 ? '${f.love} / ${Friend.loveLevels[lv]}' : '${f.love}', style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
            const SizedBox(height: 6),
            Bar(v, color: AppColors.pink, back: AppColors.pinkBg),
          ]),
        ),
        const SizedBox(height: 8),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Pertanyaan hari ini', 'Question of the day'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.pink)),
            const SizedBox(height: 2),
            Text(s.question, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            AnswerPair(f, mine, theirs),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, children: [
              if (mine == null) FilledButton(onPressed: () => answerQuestion(context, f, s.questionDay), child: Text(tr('Jawab', 'Answer'))),
              if (f.answers.keys.any((d) => d != s.questionDay)) TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AnswersScreen(id: f.id))), child: Text(tr('Lihat jawaban kita (${f.answers.length})', 'See our answers (${f.answers.length})'))),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        PartnerWater(f),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(backgroundColor: AppColors.card, side: BorderSide.none),
          onPressed: () => openFriend(context, f),
          icon: const Icon(Icons.chat_bubble_rounded, size: 18),
          label: Text(f.unread > 0 ? tr('Buka obrolan (${f.unread} baru)', 'Open chat (${f.unread} new)') : tr('Buka obrolan', 'Open chat')),
        ),
        TextButton(style: TextButton.styleFrom(foregroundColor: AppColors.ink), onPressed: () => openProfile(context, f), child: Text(tr('Atur pasangan', 'Manage partner'))),
      ]),
    );
  }
}

/// Dua cara: bagikan kode sendiri, atau masukkan kode teman.
void showAddFriend(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _AddFriend());

class _AddFriend extends StatefulWidget {
  const _AddFriend();
  @override
  State<_AddFriend> createState() => _AddFriendState();
}

class _AddFriendState extends State<_AddFriend> {
  final _code = TextEditingController();
  Invite? _mine;
  bool _busy = false, _copied = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    context.read<Social>().createInvite().then((i) {
      if (mounted) setState(() => _mine = i);
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final s = context.read<Social>(), nav = Navigator.of(context), m = ScaffoldMessenger.of(context);
    try {
      await s.join(_code.text);
      nav.pop();
      toastOn(m, tr('Permintaan dikirim. Tunggu temanmu menerimanya.', 'Request sent. Wait for your friend to accept.'), icon: Icons.person_add_rounded);
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _mine == null ? '....-....' : Social.pretty(_mine!.code);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Kodemu', 'Your code'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(tr('Kirim kode ini ke temanmu. Berlaku 24 jam. Permintaannya tetap harus kamu terima.', 'Send this code to a friend. Valid for 24 hours. You still have to accept their request.'), style: const TextStyle(color: AppColors.ink2)),
          const SizedBox(height: 12),
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(color: AppColors.sunBg, borderRadius: BorderRadius.circular(22)),
            child: FittedBox(child: SelectableText(code, key: const ValueKey('kodeku'), style: const TextStyle(fontSize: 36, letterSpacing: 3, fontWeight: FontWeight.w900))),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _mine == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: tr('Yuk sambungkan BOTJAH kita! Buka aplikasi BOTJAH, menu Teman > Tambah, lalu masukkan kode: $code', 'Let\'s connect our BOTJAHs! Open the BOTJAH app, go to Friends > Add, then enter this code: $code')));
                    if (mounted) setState(() => _copied = true);
                  },
            icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 18),
            label: Text(_copied ? tr('Tersalin, tempel di WhatsApp', 'Copied, paste it in WhatsApp') : tr('Salin undangan', 'Copy invitation')),
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()),
          Text(tr('Punya kode teman?', 'Have a friend\'s code?'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('kode-teman'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            maxLength: 12,
            onSubmitted: (_) => _join(),
            style: const TextStyle(fontSize: 20, letterSpacing: 2, fontWeight: FontWeight.w900),
            decoration: InputDecoration(hintText: 'K7QM-2XPD', errorText: _error, errorMaxLines: 2, counterText: ''),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _busy ? null : _join, child: Text(_busy ? tr('Mengirim...', 'Sending...') : tr('Kirim permintaan', 'Send request'))),
          const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()),
          Text(tr('BOTJAH di sekitarmu', 'BOTJAHs near you'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const _Nearby(),
        ]),
      ),
    );
  }
}

/// BOTJAH lain dari sinyal Bluetooth. Tidak ada contoh palsu: kosong berarti kosong.
class _Nearby extends StatefulWidget {
  const _Nearby();
  @override
  State<_Nearby> createState() => _NearbyState();
}

class _NearbyState extends State<_Nearby> {
  List<NearbyBot>? _found;
  bool _busy = false;
  String? _error;

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.locationWhenInUse].request();
      if (!mounted) return;
      _found = await context.read<BleService>().scanNearby();
    } catch (_) {
      _error = tr('Bluetooth tidak bisa dipakai. Nyalakan Bluetooth dan beri izin.', 'Bluetooth is not available. Turn on Bluetooth and allow access.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            !BleService.supported
                ? tr('Mencari BOTJAH di sekitar butuh Bluetooth, jadi hanya ada di aplikasi HP.', 'Finding nearby BOTJAHs needs Bluetooth, so it only works in the phone app.')
                : _error ??
                    (_found == null
                        ? tr('Cari BOTJAH lain yang menyala dan belum terhubung ke HP.', 'Find other BOTJAHs that are on and not connected to a phone.')
                        : _found!.isEmpty
                            ? tr('Tidak ada BOTJAH lain di dekatmu.', 'No other BOTJAH near you.')
                            : tr('${_found!.length} BOTJAH di dekatmu. Untuk berteman, tukar kode dengan pemiliknya.', '${_found!.length} BOTJAH near you. To be friends, exchange codes with the owner.')),
            style: const TextStyle(color: AppColors.ink2),
          ),
          for (final b in _found ?? const <NearbyBot>[])
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                const Icon(Icons.sensors_rounded, color: AppColors.teal),
                const SizedBox(width: 12),
                Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w900))),
                Text(b.rssi > -60 ? tr('Sangat dekat', 'Very close') : b.rssi > -78 ? tr('Dekat', 'Close') : tr('Agak jauh', 'A bit far'), style: const TextStyle(color: AppColors.ink2)),
              ]),
            ),
          if (BleService.supported) ...[const SizedBox(height: 10), OutlinedButton(onPressed: _busy ? null : _scan, child: Text(_busy ? tr('Mencari...', 'Searching...') : tr('Cari', 'Search')))],
        ]);
}
