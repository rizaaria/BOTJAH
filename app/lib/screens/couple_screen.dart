import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/social.dart';
import '../services/water.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import '../lang.dart';

String dateLabel(DateTime d) => '${d.day} ${longMonths[d.month - 1]} ${d.year}';

Future<void> answerQuestion(BuildContext context, Friend f, int day) async {
  final s = context.read<Social>(), q = f.asked[day] ?? Social.questionOn(day);
  final t = await askText(context, title: q, ok: tr('Kirim', 'Send'), max: 200);
  if (t != null && t.isNotEmpty) s.answer(f, t, day: day);
}

/// Minum pasangan hari ini.
class PartnerWater extends StatelessWidget {
  final Friend f;
  const PartnerWater(this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), n = s.glassesOf(f);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.water_drop_rounded, color: AppColors.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                n == null
                    ? tr('Belum ada kabar minum ${f.name} hari ini', 'No water update from ${f.name} today')
                    : n == 0
                        ? tr('${f.name} belum minum hari ini', '${f.name} has not had water today')
                        : tr('${f.name} sudah minum $n dari ${Water.goal} gelas', '${f.name} had $n of ${Water.goal} glasses'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              Text(tr('Dia juga melihat jumlah gelasmu', 'They can see your glass count too'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        TextButton(
          style: TextButton.styleFrom(backgroundColor: AppColors.tealBg, foregroundColor: AppColors.teal),
          onPressed: () {
            s.sendAction(f, 'sip');
            toast(context, tr('${f.name} diajak minum', '${f.name} was invited to drink'), icon: Icons.water_drop_rounded);
          },
          child: Text(tr('Ajak minum', 'Invite to drink')),
        ),
      ]),
    );
  }
}

Future<void> editSince(BuildContext context, Friend f) async {
  final s = context.read<Social>();
  final d = await showModalBottomSheet<DateTime>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _SinceSheet(f.coupleSince ?? DateTime.now(), f.name));
  if (d == null || !context.mounted) return;
  s.setSince(f, d);
  toast(context, tr('Tanggal jadian kalian ${dateLabel(d)}', 'Your anniversary is ${dateLabel(d)}'), icon: Icons.favorite_rounded);
}

class _SinceSheet extends StatefulWidget {
  final DateTime initial;
  final String name;
  const _SinceSheet(this.initial, this.name);
  @override
  State<_SinceSheet> createState() => _SinceSheetState();
}

class _SinceSheetState extends State<_SinceSheet> {
  late int _d = widget.initial.day, _m = widget.initial.month, _y = widget.initial.year;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), last = DateTime(_y, _m + 1, 0).day, day = min(_d, last), date = DateTime(_y, _m, day), future = date.isAfter(now);
    Widget pick(String key, String label, int value, Iterable<int> all, String Function(int) text, void Function(int) set) => DropdownButtonFormField<int>(
          key: ValueKey('$key-$value-$last'),
          initialValue: value,
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: InputDecoration(labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
          items: [for (final x in all) DropdownMenuItem(value: x, child: Text(text(x), maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: (x) => setState(() => set(x!)),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Tanggal jadian', 'Anniversary'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          Text(tr('Berubah juga di HP ${widget.name}.', 'This also changes on ${widget.name}\'s phone.'), style: const TextStyle(color: AppColors.ink2)),
          const SizedBox(height: 16),
          pick('bulan', tr('Bulan', 'Month'), _m, List.generate(12, (i) => i + 1), (x) => longMonths[x - 1], (x) => _m = x),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: pick('tanggal', tr('Tanggal', 'Day'), day, List.generate(last, (i) => i + 1), (x) => '$x', (x) => _d = x)),
            const SizedBox(width: 10),
            Expanded(child: pick('tahun', tr('Tahun', 'Year'), _y, List.generate(now.year - Social.oldest.year + 1, (i) => now.year - i), (x) => '$x', (x) => _y = x)),
          ]),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white),
            onPressed: future ? null : () => Navigator.pop(context, date),
            child: Text(future ? tr('Tanggalnya belum lewat', 'That date has not come yet') : tr('Simpan, hari ke-${Social.daysSince(date)}', 'Save, day ${Social.daysSince(date)}')),
          ),
        ]),
      ),
    );
  }
}

/// Semua jawaban berdua, terbaru di atas.
class AnswersScreen extends StatelessWidget {
  final String id;
  const AnswersScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Social>(), f = s.friends.where((f) => f.id == id && f.couple == CoupleState.active).firstOrNull;
    final days = (f?.answers.keys.toList() ?? [])..sort((a, b) => b - a);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Jawaban kita', 'Our answers'))),
      body: f == null || days.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(tr('Belum ada jawaban. Mulai dari pertanyaan hari ini.', 'No answers yet. Start with today\'s question.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2))))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final d = days[i];
                final (mine, theirs) = f.answers[d]!;
                return Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d == s.questionDay ? tr('Hari ini', 'Today') : dateLabel(Social.dateOf(d)), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.pink)),
                    const SizedBox(height: 2),
                    Text(f.asked[d] ?? Social.questionOn(d), style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    AnswerPair(f, mine, theirs),
                    if (s.canAnswer(f, d)) ...[const SizedBox(height: 10), FilledButton(onPressed: () => answerQuestion(context, f, d), child: Text(d == s.questionDay ? tr('Jawab', 'Answer') : tr('Susulkan jawaban', 'Add a late answer')))],
                  ]),
                );
              },
            ),
    );
  }
}

/// Jawaban dia baru terlihat sesudah saya menjawab.
class AnswerPair extends StatelessWidget {
  final Friend f;
  final String? mine, theirs;
  const AnswerPair(this.f, this.mine, this.theirs, {super.key});
  @override
  Widget build(BuildContext context) {
    const soft = TextStyle(fontSize: 14, color: AppColors.ink2);
    if (mine == null) return Text(theirs == null ? tr('Jawaban terbuka setelah kalian berdua menjawab.', 'Answers open once you have both answered.') : tr('${f.name} sudah menjawab. Jawab dulu untuk melihatnya.', '${f.name} has answered. Answer first to see it.'), style: soft);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('Kamu: $mine', 'You: $mine')),
      theirs == null ? Text(tr('Menunggu jawaban ${f.name}', 'Waiting for ${f.name}\'s answer'), style: soft) : Text('${f.name}: $theirs'),
    ]);
  }
}
