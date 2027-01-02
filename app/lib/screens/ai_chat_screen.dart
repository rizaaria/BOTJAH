import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/botjah_device.dart';
import '../services/ai_service.dart';
import '../services/progress.dart';
import '../services/talk.dart';
import '../widgets/voice_help.dart';
import '../widgets/cat_face.dart';
import '../widgets/ui.dart';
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
  late final _talk = context.read<Talk>();
  late final _ideas = ([...chatIdeas]..shuffle()).take(5).toList();

  @override
  void initState() {
    super.initState();
    _talk.chatOpen = true;
  }

  @override
  void dispose() {
    _text.dispose();
    _talk.chatOpen = false;
    super.dispose();
  }

  void _send(String t, {bool idea = false}) {
    if (t.trim().isEmpty || _ai.chat.busy) return;
    if (idea) context.read<Progress>().record(Act.lesson);
    _text.clear();
    _talk.send(t);
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiService>(), d = context.watch<BotjahDevice>(), talk = context.watch<Talk>(), c = ai.chat, log = c.msgs;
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
        actions: [
          if (talk.speech.supported)
            IconButton(
              tooltip: talk.voice ? tr('Matikan suara BOTJAH', 'Mute BOTJAH\'s voice') : tr('Nyalakan suara BOTJAH', 'Turn on BOTJAH\'s voice'),
              onPressed: () {
                talk.setVoice(!talk.voice);
                toast(context, !talk.voice ? tr('BOTJAH menjawab dengan tulisan saja', 'BOTJAH answers in text only') : d.isDemo ? tr('BOTJAH bicara lewat speaker HP', 'BOTJAH talks through your phone') : tr('BOTJAH bicara lewat speakernya', 'BOTJAH talks through its speaker'));
              },
              icon: Icon(talk.voice ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            ),
          if (log.isNotEmpty) IconButton(tooltip: tr('Obrolan baru', 'New chat'), onPressed: ai.newChat, icon: const Icon(Icons.add_comment_rounded)), const SizedBox(width: 4),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(reverse: true, padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
            if (c.busy) const _Typing(),
            for (final m in log.reversed) _Bubble(m.text, m.me, listen: !m.me && !m.note && talk.speech.supported),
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
  final bool me, listen;
  const _Bubble(this.text, this.me, {this.listen = false});
  @override
  Widget build(BuildContext context) => Align(
        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 480) * .78),
          decoration: BoxDecoration(color: me ? AppColors.accent : AppColors.card, borderRadius: BorderRadius.circular(20).copyWith(bottomRight: Radius.circular(me ? 6 : 20), bottomLeft: Radius.circular(me ? 20 : 6))),
          child: !listen
              ? Text(text, style: TextStyle(color: me ? Colors.white : AppColors.ink))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(text, style: const TextStyle(color: AppColors.ink)), _Listen(text)]),
        ),
      );
}

/// Dengarkan satu jawaban di speaker HP.
class _Listen extends StatefulWidget {
  final String text;
  const _Listen(this.text);
  @override
  State<_Listen> createState() => _ListenState();
}

class _ListenState extends State<_Listen> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  await sayOnPhone(context, widget.text);
                  if (mounted) setState(() => _busy = false);
                },
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2, right: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_busy ? Icons.hourglass_top_rounded : Icons.volume_up_rounded, size: 18, color: AppColors.accent),
              const SizedBox(width: 6),
              Flexible(child: Text(_busy ? tr('Menyiapkan...', 'Preparing...') : tr('Dengarkan', 'Listen'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accent))),
            ]),
          ),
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
