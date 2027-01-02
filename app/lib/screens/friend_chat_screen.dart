import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/botjah_link.dart';
import '../services/inbox.dart';
import '../services/notif.dart';
import '../services/social.dart';
import '../services/virtual_botjah.dart';
import '../models/botjah_device.dart';
import 'vow_sheet.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'contacts_screen.dart';
import 'main_bareng.dart';
import 'friends_screen.dart';
import '../lang.dart';

class FriendChatScreen extends StatefulWidget {
  final String id;
  const FriendChatScreen({super.key, required this.id});
  @override
  State<FriendChatScreen> createState() => _FriendChatScreenState();
}

class _FriendChatScreenState extends State<FriendChatScreen> {
  final _text = TextEditingController();
  late final _s = context.read<Social>();

  @override
  void initState() {
    super.initState();
    _s.openChat = widget.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars(); // jangan menutupi kolom tulis
      final f = _friend;
      if (f == null) return;
      _s.read(f);
      context.read<Notif>().clear(f.id);
    });
  }

  Friend? get _friend => _s.friends.where((f) => f.id == widget.id).firstOrNull;

  @override
  void dispose() {
    if (_s.openChat == widget.id) _s.openChat = null;
    _text.dispose();
    super.dispose();
  }

  void _send(Friend f) {
    if (_text.text.trim().isEmpty) return;
    _s.sendText(f, _text.text);
    _text.clear();
  }

  void _walkie(Friend f) {
    if (!context.read<BotjahLink>().isConnected) return toast(context, tr('Hubungkan BOTJAH dulu. Suara direkam lewat mic-nya.', 'Connect BOTJAH first. Voice is recorded with its mic.'));
    setState(() => _s.walkieTo = _s.walkieTo == f.id ? null : f.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), f = s.friends.where((f) => f.id == widget.id).firstOrNull;
    if (f == null) return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('Teman ini sudah tidak ada di daftarmu.', 'This friend is no longer on your list.'))));
    final msgs = s.messages(f), waiting = s.walkieTo == f.id;
    final (lv, v) = f.bondLevel;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(onTap: () => openProfile(context, f), child: Row(children: [
          FaceAvatar(mood: f.mood, size: 40, online: f.online),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, height: 1.2)),
              Text(seenLabel(f), style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w500, color: AppColors.ink2)),
            ]),
          ),
        ])),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('Lainnya', 'More'),
            color: AppColors.card,
            onSelected: (x) async {
              if (x == 'profile') return openProfile(context, f);
              if (x == 'couple') return showVow(context, f);
              if (x == 'end') return askEndCouple(context, f);
              final nav = Navigator.of(context);
              if (await askRemoveFriend(context, f)) nav.popUntil((r) => r.isFirst);
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'profile', child: Text(tr('Lihat profil', 'View profile'))),
              if (f.couple == CoupleState.none && s.partner == null) PopupMenuItem(value: 'couple', child: Text(tr('Ajak jadi pasangan', 'Invite as partner'))),
              if (f.couple == CoupleState.active) PopupMenuItem(value: 'end', child: Text(tr('Akhiri status pasangan', 'End partner status'))),
              PopupMenuItem(value: 'remove', child: Text(tr('Hapus teman', 'Remove friend'))),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            Text(Friend.bondNames[lv - 1], style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
            const SizedBox(width: 10),
            Expanded(child: Bar(v)),
            const SizedBox(width: 10),
            Text(lv < 5 ? Friend.bondNames[lv] : tr('Puncak', 'Max'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          ]),
        ),
        if (f.couple == CoupleState.asked) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: CoupleAsk(f)),
        Expanded(
          child: msgs.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(tr('Sapa ${f.name} duluan. Pesanmu muncul di layar BOTJAH-nya.', 'Say hi to ${f.name} first. Your message appears on their BOTJAH screen.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2))))
              : ListView.builder(reverse: true, padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), itemCount: msgs.length, itemBuilder: (_, i) => _Bubble(msgs[msgs.length - 1 - i], f)),
        ),
        if (waiting)
          Container(
            color: AppColors.tealBg,
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(children: [
              const Icon(Icons.graphic_eq_rounded, color: AppColors.teal),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('Tahan telinga kanan BOTJAH dan bicara. Suaranya dikirim ke ${f.name}.', 'Hold BOTJAH\'s right ear and talk. The voice is sent to ${f.name}.'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.teal))),
              if (context.read<BotjahLink>().demo) TextButton(onPressed: () => _sample(f), child: Text(tr('Kirim contoh', 'Send a sample'))) else IconButton(tooltip: tr('Batal', 'Cancel'), onPressed: () => _walkie(f), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
            child: Row(children: [
              IconButton(tooltip: tr('Kirim pelukan', 'Send a hug'), onPressed: () => s.sendAction(f, 'hug'), icon: const Icon(Icons.favorite_rounded, color: AppColors.pink)),
              IconButton(tooltip: tr('Main dan suara', 'Games and voice'), onPressed: () => showPlay(context, f, voice: () => _walkie(f)), icon: const Icon(Icons.sports_esports_rounded, color: AppColors.teal)),
              Expanded(
                child: TextField(
                  key: const ValueKey('pesan-teman'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(f),
                  decoration: InputDecoration(hintText: tr('Tulis pesan', 'Write a message'), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: tr('Kirim', 'Send'), onPressed: () => _send(f), icon: const Icon(Icons.send_rounded), style: IconButton.styleFrom(backgroundColor: AppColors.sun, foregroundColor: AppColors.ink, fixedSize: const Size(48, 48))),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Mode tanpa alat: tidak ada mic, jadi kirim contoh suara.
  void _sample(Friend f) {
    final v = context.read<BotjahLink>().virtual;
    v.holdEar(Ear.right);
    if (v.mood != MoodType.listening) v.holdEar(Ear.right); // tadi tidur, baru bangun
    v.releaseEar(Ear.right);
    setState(() {});
  }
}

class _Bubble extends StatelessWidget {
  final SocialMsg m;
  final Friend f;
  const _Bubble(this.m, this.f);

  @override
  Widget build(BuildContext context) {
    String two(int v) => v.toString().padLeft(2, '0');
    final fg = m.me ? Colors.white : AppColors.ink;
    final action = Social.actions[m.kind], game = m.kind == 'suit' || m.kind == 'draw';
    return Align(
      alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: m.me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .74),
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: m.kind == 'voice' ? 4 : 10),
            decoration: BoxDecoration(
              color: game ? (m.me ? AppColors.accentBg : AppColors.card) : action != null ? (m.kind == 'sip' ? AppColors.tealBg : AppColors.pinkBg) : m.me ? AppColors.accent : AppColors.card,
              borderRadius: BorderRadius.circular(20).copyWith(bottomRight: Radius.circular(m.me ? 6 : 20), bottomLeft: Radius.circular(m.me ? 20 : 6)),
            ),
            child: game
                ? GameBubble(m, f)
                : action != null
                ? Row(mainAxisSize: MainAxisSize.min, children: [Icon(m.kind == 'sip' ? Icons.water_drop_rounded : Icons.favorite_rounded, color: m.kind == 'sip' ? AppColors.teal : AppColors.pink, size: 18), const SizedBox(width: 8), Text(action, style: TextStyle(fontWeight: FontWeight.w900, color: m.kind == 'sip' ? AppColors.teal : AppColors.pink))])
                : m.kind == 'voice'
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: tr('Putar suara', 'Play voice'),
                          icon: Icon(Icons.play_circle_fill_rounded, size: 32, color: fg),
                          onPressed: () async {
                            final sm = ScaffoldMessenger.of(context);
                            if (!await context.read<Inbox>().play(m.voice!)) toastOn(sm, tr('Suara tidak bisa diputar di perangkat ini.', 'Voice cannot be played on this device.'));
                          },
                        ),
                        Text('${(m.voice!.duration.inMilliseconds / 1000).toStringAsFixed(1)} ${tr('detik', 'sec')}', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                        if (context.select<BotjahLink, bool>((l) => l.canPlayOnDevice))
                          IconButton(
                            tooltip: tr('Putar di BOTJAH', 'Play on BOTJAH'),
                            icon: Icon(Icons.speaker_rounded, size: 24, color: fg),
                            onPressed: () => context.read<BotjahLink>().playOnDevice(m.voice!),
                          ),
                      ])
                    : Text(m.text, style: TextStyle(color: fg)),
          ),
          const SizedBox(height: 2),
          Text(tr('${two(m.at.hour)}:${two(m.at.minute)}${m.me ? m.delivered ? ' · Sampai' : ' · Menunggu ${f.name} aktif' : ''}', '${two(m.at.hour)}:${two(m.at.minute)}${m.me ? m.delivered ? ' · Delivered' : ' · Waiting for ${f.name}' : ''}'), style: const TextStyle(fontSize: 12, color: AppColors.ink3)),
        ]),
      ),
    );
  }
}
