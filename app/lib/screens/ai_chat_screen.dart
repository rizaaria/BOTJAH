import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/botjah_device.dart';
import '../services/ble_types.dart';
import '../services/botjah_link.dart';
import '../services/ai_chat.dart';
import '../services/ai_service.dart';
import '../services/inbox.dart';
import '../services/progress.dart';
import '../services/voice_clip.dart';
import '../widgets/cat_face.dart';
import '../lang.dart';

List<String> get chatIdeas => [
  tr('Ceritakan dongeng pendek', 'Tell me a short story'), tr('Kasih aku tebak-tebakan', 'Give me a riddle'), tr('Aku lagi capek, temani ya', 'I\'m tired, keep me company'), tr('Hibur aku dong', 'Cheer me up'), tr('Kasih fakta unik', 'Tell me a fun fact'), tr('Bantu aku pilih makan siang', 'Help me pick lunch'),
  tr('Ajari aku 3 kata bahasa Inggris', 'Teach me 3 Indonesian words'), tr('Kasih ide buat akhir pekan', 'Ideas for the weekend'), tr('Dengarkan ceritaku hari ini', 'Listen to my story today'), tr('Bantu aku susun rencana hari ini', 'Help me plan today'), tr('Buatkan pantun lucu', 'Write a funny rhyme'), tr('Ajak aku tarik napas pelan', 'Breathe slowly with me'),
];

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _text = TextEditingController();
  late final _ai = context.read<AiService>();
  late final _inbox = context.read<Inbox>();
  late final _ideas = ([...chatIdeas]..shuffle()).take(5).toList();

  @override
  void initState() {
    super.initState();
    _inbox.onVoiceForChat = _onVoice;
  }

  late final _link = context.read<BotjahLink>();

  @override
  void dispose() {
    _text.dispose();
    _inbox.onVoiceForChat = null;
    super.dispose();
  }

  void _note(AiChat c, String t) => _ai.add(c, AiMsg(t, note: true));

  void _send(String t, {bool idea = false}) {
    if (t.trim().isEmpty || _ai.chat.busy) return;
    if (idea) context.read<Progress>().record(Act.lesson);
    _text.clear();
    _reply(_ai.chat, t.trim());
  }

  /// Suara dari telinga kanan saat chat terbuka: ubah jadi teks, lalu dijawab. Jawabannya juga tampil di layar BOTJAH.
  Future<void> _onVoice(VoiceClip clip) async {
    final c = _ai.chat;
    if (!mounted || c.busy) return;
    if (context.read<BotjahLink>().demo) return _note(c, tr('Itu contoh suara dari BOTJAH virtual, jadi tidak dikirim ke AI.', 'That was a sample voice from the virtual BOTJAH, so it was not sent to the AI.'));
    if (!_ai.canHear) return _note(c, tr('Suaramu tersimpan di Beranda. Supaya aku bisa menjawab suara, pilih AI gratis di Pengaturan.', 'Your voice is saved on Home. To get answers to your voice, choose a free AI in Settings.'));
    _ai.setBusy(c, true);
    _link.aiFace(aiThinking);
    try {
      final text = await _ai.transcribe(clip);
      mounted ? await _reply(c, text, toDevice: true) : _ai.setBusy(c, false);
    } on AiException catch (e) {
      _fail(c, e.message);
    }
  }

  /// Jawaban selalu masuk ke obrolan asalnya, walau layarnya sudah ditutup atau pindah obrolan.
  Future<void> _reply(AiChat c, String text, {bool toDevice = false}) async {
    final link = _link, device = context.read<BotjahDevice>();
    context.read<Progress>().record(Act.chat);
    c.busy = true;
    _ai.add(c, AiMsg(text, me: true));
    link.aiFace(aiThinking);

    final String answer;
    if (_ai.provider == AiProvider.off) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      answer = _ai.localFallback(text);
    } else {
      try {
        answer = await _ai.ask(text, chat: c);
      } on AiException catch (e) {
        return _fail(c, e.message);
      }
    }
    toDevice ? link.notifyMessage(device.name, answer) : link.aiFace(aiAnswer, answer);
    c.busy = false;
    _ai.add(c, AiMsg(answer));
  }

  void _fail(AiChat c, String msg) {
    c.busy = false;
    _link.aiFace(aiFailed);
    _note(c, msg);
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiService>(), d = context.watch<BotjahDevice>(), c = ai.chat, log = c.msgs;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          ClipOval(child: CatFace(mood: c.busy ? MoodType.thinking : d.mood, size: 42)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, height: 1.2)),
              Text(ai.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w500, color: ai.ready ? AppColors.ok : AppColors.ink2)),
            ]),
          ),
        ]),
        actions: [if (log.isNotEmpty) IconButton(tooltip: tr('Obrolan baru', 'New chat'), onPressed: ai.newChat, icon: const Icon(Icons.add_comment_rounded)), const SizedBox(width: 4)],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(reverse: true, padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
            if (c.busy) const _Typing(),
            for (final m in log.reversed) _Bubble(m.text, m.me),
            if (log.isEmpty && ai.cloud)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(tr('Pesanmu dikirim ke AI Groq untuk dijawab. Jangan tulis data pribadi seperti alamat atau kata sandi.', 'Your messages are sent to Groq AI to be answered. Do not write private data such as addresses or passwords.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
              ),
            if (log.isEmpty) _Bubble(tr('Hai! Aku ${d.name}. Mau cerita apa hari ini?', 'Hi! I\'m ${d.name}. What\'s on your mind today?'), false),
          ]),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _ideas.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ActionChip(
              label: Text(_ideas[i]),
              labelStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.accent),
              backgroundColor: AppColors.accentBg,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              onPressed: () => _send(_ideas[i], idea: true),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('pesan-ai'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: InputDecoration(hintText: tr('Tulis pesan', 'Write a message'), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: tr('Kirim', 'Send'), onPressed: c.busy ? null : () => _send(_text.text), icon: const Icon(Icons.send_rounded), style: IconButton.styleFrom(backgroundColor: AppColors.sun, foregroundColor: AppColors.ink, fixedSize: const Size(48, 48))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool me;
  const _Bubble(this.text, this.me);
  @override
  Widget build(BuildContext context) => Align(
        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .78),
          decoration: BoxDecoration(color: me ? AppColors.accent : AppColors.card, borderRadius: BorderRadius.circular(20).copyWith(bottomRight: Radius.circular(me ? 6 : 20), bottomLeft: Radius.circular(me ? 20 : 6))),
          child: Text(text, style: TextStyle(color: me ? Colors.white : AppColors.ink)),
        ),
      );
}

class _Typing extends StatelessWidget {
  const _Typing();
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [const ClipOval(child: CatFace(mood: MoodType.thinking, size: 30)), const SizedBox(width: 10), Text(tr('Lagi mikir...', 'Thinking...'), style: const TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w700))])),
      );
}
