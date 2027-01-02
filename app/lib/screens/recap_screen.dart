import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../services/progress.dart';
import '../services/water.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'home_screen.dart' show moodChoices;

/// Rekap satu bulan: perasaan, minum, makan, dan kegiatan. Semua dari catatan di HP ini.
class RecapScreen extends StatefulWidget {
  const RecapScreen({super.key, this.month});
  final DateTime? month;
  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  late final _p = context.read<Progress>();
  late final _now = DateTime.parse(_p.today);
  late DateTime _month = widget.month ?? DateTime(_now.year, _now.month);

  void _go(int d) => setState(() => _month = DateTime(_month.year, _month.month + d));

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), r = p.recap(_month);
    final current = _month.year == _now.year && _month.month == _now.month;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Rekap bulanan', 'Monthly recap'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Row(children: [
          IconButton(tooltip: tr('Bulan sebelumnya', 'Previous month'), onPressed: _month.isAfter(p.firstMonth) ? () => _go(-1) : null, icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: Text('${longMonths[_month.month - 1]} ${_month.year}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          IconButton(tooltip: tr('Bulan berikutnya', 'Next month'), onPressed: current ? null : () => _go(1), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const SizedBox(height: 8),
        if (r.empty)
          Panel(child: Text(tr('Belum ada catatan di bulan ini.', 'Nothing recorded this month yet.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)))
        else ...[
          _Moods(r),
          const SizedBox(height: 10),
          _Daily(key: ValueKey('minum-$_month'), r: r, act: Act.water, goal: Water.goal, icon: Icons.water_drop_rounded, color: AppColors.teal, title: tr('Minum', 'Water'), unit: tr('gelas', 'glasses')),
          const SizedBox(height: 10),
          _Daily(key: ValueKey('makan-$_month'), r: r, act: Act.eat, goal: Meals.goal, icon: Icons.restaurant_rounded, color: AppColors.amber, title: tr('Makan', 'Meals'), unit: tr('kali', 'meals')),
          const SizedBox(height: 10),
          _Others(r),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text(tr('Catatan ini hanya bisa dilihat olehmu di aplikasi.', 'Only you can see these records in the app.'), style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
        ),
      ]),
    );
  }
}

const _title = TextStyle(fontSize: 16, fontWeight: FontWeight.w900);
const _soft = TextStyle(fontSize: 13, color: AppColors.ink2);

class _Moods extends StatelessWidget {
  final MonthRecap r;
  const _Moods(this.r);

  @override
  Widget build(BuildContext context) {
    final n = [for (var i = 0; i < moodChoices.length; i++) r.moodDays(i)], most = n.reduce(math.max), top = n.lastIndexOf(most);
    final lead = r.month.weekday - 1, cells = lead + r.moods.length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Perasaan', 'Feelings'), style: _title),
        if (most == 0) Text(tr('Belum ada perasaan yang dicatat.', 'No feelings recorded.'), style: _soft) else ...[
          Text(tr('Paling sering: ${moodChoices[top].$2}, $most hari', 'Most often: ${moodChoices[top].$2}, $most ${most == 1 ? 'day' : 'days'}'), style: _soft),
          const SizedBox(height: 12),
          for (var i = n.length - 1; i >= 0; i--)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                FaceAvatar(mood: moodChoices[i].$1.index, size: 30),
                const SizedBox(width: 10),
                SizedBox(width: 72, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(moodChoices[i].$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)))),
                const SizedBox(width: 8),
                Expanded(child: Bar(n[i] / most)),
                SizedBox(width: 34, child: Text('${n[i]}', textAlign: TextAlign.end, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900))),
              ]),
            ),
          const Padding(padding: EdgeInsets.fromLTRB(0, 4, 0, 12), child: Divider()),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(shortDays[(i + 1) % 7], style: const TextStyle(fontSize: 12, color: AppColors.ink2))))]),
          const SizedBox(height: 6),
          for (var w = 0; w * 7 < cells; w++)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                for (var i = w * 7 - lead; i < w * 7 - lead + 7; i++)
                  Expanded(
                    child: i < 0 || i >= r.moods.length
                        ? const SizedBox(height: 34)
                        : Center(
                            child: r.moods[i] != null
                                ? Semantics(label: '${i + 1}: ${moodChoices[r.moods[i]!].$2}', child: FaceAvatar(mood: moodChoices[r.moods[i]!].$1.index, size: 34))
                                : Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(color: AppColors.card2, shape: BoxShape.circle),
                                    child: Text('${i + 1}', textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 12, color: AppColors.ink2)),
                                  ),
                          ),
                  ),
              ]),
            ),
        ],
      ]),
    );
  }
}

/// Jumlah per hari. Ketuk batangnya untuk melihat angka hari itu.
class _Daily extends StatefulWidget {
  final MonthRecap r;
  final Act act;
  final int goal;
  final IconData icon;
  final Color color;
  final String title, unit;
  const _Daily({super.key, required this.r, required this.act, required this.goal, required this.icon, required this.color, required this.title, required this.unit});
  @override
  State<_Daily> createState() => _DailyState();
}

class _DailyState extends State<_Daily> {
  int? _day;

  @override
  Widget build(BuildContext context) {
    final w = widget, per = w.r.per(w.act), sum = w.r.sum(w.act), met = w.r.daysWith(w.act, w.goal), avg = w.r.average(w.act);
    final top = math.max(w.goal, per.reduce(math.max)).toDouble();
    Widget stat(String v, String t) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w900)), Text(t, style: _soft)])));
    final d = _day;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(w.icon, color: w.color, size: 22), const SizedBox(width: 8), Text(w.title, style: _title)]),
        if (sum == 0)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('Belum ada catatan.', 'Nothing recorded.'), style: _soft))
        else ...[
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stat('$sum', w.unit),
            stat(avg.toStringAsFixed(1).replaceAll('.', Lang.en ? '.' : ','), tr('rata-rata per hari', 'average per day')),
            stat('$met', tr('hari capai target', 'days on target')),
          ]),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (_, c) {
            final slot = c.maxWidth / per.length;
            void pick(Offset o) => setState(() => _day = (o.dx / slot).floor().clamp(0, per.length - 1));
            return Semantics(
              label: [for (final (i, n) in per.indexed) if (n > 0) '${i + 1}: $n'].join(', '),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (e) => pick(e.localPosition),
                onHorizontalDragUpdate: (e) => pick(e.localPosition),
                child: CustomPaint(size: Size(c.maxWidth, 96), painter: _BarsPainter(per, w.goal / top, top, w.color, d)),
              ),
            );
          }),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final i in [1, 8, 15, 22, per.length]) Text('$i', style: const TextStyle(fontSize: 12, color: AppColors.ink2))]),
          const SizedBox(height: 6),
          Text(
            d == null ? tr('Garis putus-putus: target ${w.goal} ${w.unit}. Ketuk batang untuk melihat harinya.', 'Dashed line: target of ${w.goal} ${w.unit}. Tap a bar to see the day.') : '${d + 1} ${longMonths[w.r.month.month - 1]}: ${per[d]} ${w.unit}',
            style: d == null ? _soft : const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
          ),
        ],
      ]),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.per, this.goal, this.top, this.color, this.picked);
  final List<int> per;
  final double goal, top;
  final Color color;
  final int? picked;

  @override
  void paint(Canvas c, Size s) {
    final slot = s.width / per.length, w = slot - 2.5, line = Paint()..color = AppColors.line;
    c.drawRect(Rect.fromLTWH(0, s.height - 1, s.width, 1), line);
    for (final (i, n) in per.indexed) {
      if (n == 0) continue;
      final h = (s.height - 6) * n / top, dim = picked != null && picked != i;
      c.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(i * slot + 1.25, s.height - h, w, h), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
        Paint()..color = dim ? color.withValues(alpha: .4) : color,
      );
    }
    final y = s.height - (s.height - 6) * goal, dash = Paint()
      ..color = AppColors.ink3
      ..strokeWidth = 1.2;
    for (var x = 0.0; x < s.width; x += 7) {
      c.drawLine(Offset(x, y), Offset(math.min(x + 4, s.width), y), dash);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter o) => o.picked != picked || o.per != per;
}

class _Others extends StatelessWidget {
  final MonthRecap r;
  const _Others(this.r);
  @override
  Widget build(BuildContext context) {
    final rows = [
      (Icons.flag_rounded, tr('Misi selesai', 'Missions done'), r.sum(Act.questDone)),
      (Icons.timer_rounded, tr('Sesi fokus', 'Focus sessions'), r.sum(Act.focus)),
      (Icons.chat_bubble_rounded, tr('Pesan ke BOTJAH', 'Messages to BOTJAH'), r.sum(Act.chat)),
      (Icons.back_hand_rounded, tr('Elusan', 'Pets'), r.sum(Act.pet)),
      (Icons.favorite_rounded, tr('Pelukan ke teman', 'Hugs to friends'), r.sum(Act.hug)),
    ];
    return MenuGroup([for (final (i, t, n) in rows) MenuRow(i, t, trailing: Padding(padding: const EdgeInsets.only(right: 6), child: Text('$n', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))))]);
  }
}
