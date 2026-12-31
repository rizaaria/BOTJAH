import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/botjah_link.dart';
import '../services/inbox.dart';
import '../services/notif.dart';
import '../services/social.dart';
import '../services/virtual_botjah.dart';
import '../models/botjah_device.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'friends_screen.dart';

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
    if (!context.read<BotjahLink>().isConnected) return toast(context, 'Hubungkan BOTJAH dulu. Suara direkam lewat mic-nya.');
    setState(() => _s.walkieTo = _s.walkieTo == f.id ? null : f.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), f = s.friends.where((f) => f.id == widget.id).firstOrNull;
    if (f == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Teman ini sudah tidak ada di daftarmu.')));
    final msgs = s.messages(f), waiting = s.walkieTo == f.id;
    final (lv, v) = f.bondLevel;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          FaceAvatar(mood: f.mood, size: 40, online: f.online),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, height: 1.2)),
              Text(seenLabel(f), style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w500, color: AppColors.ink2)),
            ]),
          ),
        ]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Lainnya',
            color: AppColors.card,
            onSelected: (x) async {
              if (x == 'couple') return askToBeCouple(context, f);
              final end = x == 'end';
              final yes = await confirm(context,
                  title: end ? 'Akhiri status pasangan?' : 'Hapus ${f.name}?',
                  body: end ? 'Level dan jawaban kalian berdua dihapus. Kalian tetap berteman.' : 'Obrolan kalian di HP ini dihapus, dan kamu hilang dari daftar temannya.',
                  ok: end ? 'Akhiri' : 'Hapus');
              if (!yes) return;
              end ? s.endCouple(f) : s.remove(f);
              if (!end && context.mounted) Navigator.pop(context);
            },
            itemBuilder: (_) => [
              if (f.couple == CoupleState.none && s.partner == null) const PopupMenuItem(value: 'couple', child: Text('Ajak jadi pasangan')),
              if (f.couple == CoupleState.active) const PopupMenuItem(value: 'end', child: Text('Akhiri status pasangan')),
              const PopupMenuItem(value: 'remove', child: Text('Hapus teman')),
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
            Text(lv < 5 ? Friend.bondNames[lv] : 'Puncak', style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
          ]),
        ),
        if (f.couple == CoupleState.asked) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: CoupleAsk(f)),
        Expanded(
          child: msgs.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text('Sapa ${f.name} duluan. Pesanmu muncul di layar BOTJAH-nya.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2))))
              : ListView.builder(reverse: true, padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), itemCount: msgs.length, itemBuilder: (_, i) => _Bubble(msgs[msgs.length - 1 - i], f)),
        ),
        if (waiting)
          Container(
            color: AppColors.tealBg,
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(children: [
              const Icon(Icons.graphic_eq_rounded, color: AppColors.teal),
              const SizedBox(width: 10),
              Expanded(child: Text('Tahan telinga kanan BOTJAH dan bicara. Suaranya dikirim ke ${f.name}.', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.teal))),
              if (context.read<BotjahLink>().demo) TextButton(onPressed: () => _sample(f), child: const Text('Kirim contoh')) else IconButton(tooltip: 'Batal', onPressed: () => _walkie(f), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
            child: Row(children: [
              IconButton(tooltip: 'Kirim pelukan', onPressed: () => s.sendAction(f, 'hug'), icon: const Icon(Icons.favorite_rounded, color: AppColors.pink)),
              IconButton(tooltip: 'Kirim suara', onPressed: () => _walkie(f), icon: Icon(Icons.graphic_eq_rounded, color: waiting ? AppColors.accent : AppColors.teal)),
              Expanded(
                child: TextField(
                  key: const ValueKey('pesan-teman'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(f),
                  decoration: const InputDecoration(hintText: 'Tulis pesan', contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: 'Kirim', onPressed: () => _send(f), icon: const Icon(Icons.send_rounded), style: IconButton.styleFrom(backgroundColor: AppColors.sun, foregroundColor: AppColors.ink, fixedSize: const Size(48, 48))),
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
    final action = Social.actions[m.kind];
    return Align(
      alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: m.me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .74),
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: m.kind == 'voice' ? 4 : 10),
            decoration: BoxDecoration(
              color: action != null ? (m.kind == 'sip' ? AppColors.tealBg : AppColors.pinkBg) : m.me ? AppColors.accent : AppColors.card,
              borderRadius: BorderRadius.circular(20).copyWith(bottomRight: Radius.circular(m.me ? 6 : 20), bottomLeft: Radius.circular(m.me ? 20 : 6)),
            ),
            child: action != null
                ? Row(mainAxisSize: MainAxisSize.min, children: [Icon(m.kind == 'sip' ? Icons.water_drop_rounded : Icons.favorite_rounded, color: m.kind == 'sip' ? AppColors.teal : AppColors.pink, size: 18), const SizedBox(width: 8), Text(action, style: TextStyle(fontWeight: FontWeight.w900, color: m.kind == 'sip' ? AppColors.teal : AppColors.pink))])
                : m.kind == 'voice'
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Putar suara',
                          icon: Icon(Icons.play_circle_fill_rounded, size: 32, color: fg),
                          onPressed: () async {
                            final sm = ScaffoldMessenger.of(context);
                            if (!await context.read<Inbox>().play(m.voice!)) toastOn(sm, 'Suara tidak bisa diputar di perangkat ini.');
                          },
                        ),
                        Text('${(m.voice!.duration.inMilliseconds / 1000).toStringAsFixed(1)} detik', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                      ])
                    : Text(m.text, style: TextStyle(color: fg)),
          ),
          const SizedBox(height: 2),
          Text('${two(m.at.hour)}:${two(m.at.minute)}${m.me ? m.delivered ? ' · Sampai' : ' · Menunggu ${f.name} aktif' : ''}', style: const TextStyle(fontSize: 12, color: AppColors.ink3)),
        ]),
      ),
    );
  }
}
