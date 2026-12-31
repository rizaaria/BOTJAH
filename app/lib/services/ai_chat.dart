import 'dart:math';

/// Satu gelembung di obrolan AI. [note] = pesan dari aplikasi (misalnya kesalahan): tidak disimpan dan tidak dikirim ke AI.
class AiMsg {
  final String text;
  final bool me, note;
  const AiMsg(this.text, {this.me = false, this.note = false});
}

/// Satu obrolan dengan BOTJAH.
class AiChat {
  final String id;
  String title;
  DateTime at;
  final List<AiMsg> msgs;

  /// Pesan terakhir yang dikirim ke AI sebagai ingatan.
  final List<Map<String, String>> context = [];
  bool busy = false, deleted = false;

  AiChat({String? id, this.title = '', DateTime? at, List<AiMsg>? msgs})
      : id = id ?? '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(1000)}',
        at = at ?? DateTime.now(),
        msgs = msgs ?? [];

  static const maxChats = 50, maxMsgs = 100, maxTitle = 60, maxContext = 10;

  static String titleFrom(String s) {
    final t = s.replaceAll(RegExp(r'\s+'), ' ').trim(), r = t.runes;
    return r.length <= maxTitle ? t : '${String.fromCharCodes(r.take(maxTitle)).trim()}...';
  }

  String get last => msgs.where((m) => !m.note).lastOrNull?.text.replaceAll(RegExp(r'\s+'), ' ') ?? '';

  void recall() {
    final l = msgs.where((m) => !m.note).toList();
    context
      ..clear()
      ..addAll([for (final m in l.skip(max(0, l.length - maxContext))) {'role': m.me ? 'user' : 'assistant', 'content': m.text}]);
  }

  Map<String, Object> toJson() => {'i': id, 't': title, 'a': at.millisecondsSinceEpoch, 'm': [for (final m in msgs) if (!m.note) [m.me ? 1 : 0, m.text]]};
  factory AiChat.fromJson(Map j) => AiChat(
        id: j['i'] as String,
        title: j['t'] as String,
        at: DateTime.fromMillisecondsSinceEpoch(j['a'] as int),
        msgs: [for (final m in j['m'] as List) AiMsg((m as List)[1] as String, me: m[0] == 1)],
      );
}
