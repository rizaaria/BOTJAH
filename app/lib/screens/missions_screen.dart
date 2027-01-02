import 'package:flutter/material.dart' hide Badge;
import 'package:provider/provider.dart';
import '../services/progress.dart';
import '../models/aksesori.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import '../lang.dart';

IconData actIcon(Act a) => switch (a) {
      Act.play => Icons.sports_esports_rounded,
      Act.pet => Icons.back_hand_rounded,
      Act.earTap => Icons.touch_app_rounded,
      Act.shake => Icons.vibration_rounded,
      Act.charge => Icons.bolt_rounded,
      Act.dress => Icons.checkroom_rounded,
      Act.desk => Icons.desk_rounded,
      Act.chat || Act.voiceChat || Act.message => Icons.chat_bubble_rounded,
      Act.lesson => Icons.lightbulb_rounded,
      Act.moodCheck => Icons.mood_rounded,
      Act.water => Icons.water_drop_rounded,
      Act.eat => Icons.restaurant_rounded,
      Act.focus => Icons.timer_rounded,
      Act.alarm => Icons.alarm_rounded,
      Act.guess || Act.guessPerfect => Icons.extension_rounded,
      Act.expression => Icons.theater_comedy_rounded,
      Act.addFriend => Icons.person_add_rounded,
      Act.hug || Act.pinch => Icons.favorite_rounded,
      Act.walkie => Icons.graphic_eq_rounded,
      Act.answer => Icons.quiz_rounded,
      Act.questDone || Act.allDone => Icons.flag_rounded,
    };

class MissionsScreen extends StatelessWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>();
    final now = DateTime.now(), left = DateTime(now.year, now.month, now.day + 1).difference(now);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Misi', 'Missions'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Panel(
          color: AppColors.ink,
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Level ${p.level}', style: const TextStyle(color: Colors.white, fontSize: 26, height: 1.1, fontWeight: FontWeight.w900)),
                  Text(p.levelName, style: const TextStyle(color: Color(0xFFD9D5F2), fontWeight: FontWeight.w700)),
                ]),
              ),
              Icon(Icons.local_fire_department_rounded, color: p.streakSafe ? AppColors.sun : const Color(0xFF9B95BD), size: 34),
              const SizedBox(width: 6),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('${p.streak} hari', '${p.streak} ${p.streak == 1 ? 'day' : 'days'}'), style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.1, fontWeight: FontWeight.w900)),
                Text(tr('Terbaik ${p.bestStreak}', 'Best ${p.bestStreak}'), style: const TextStyle(color: Color(0xFFD9D5F2), fontSize: 13)),
              ]),
            ]),
            const SizedBox(height: 14),
            Bar(p.levelProgress, color: AppColors.sun, back: const Color(0xFF453D6B), height: 10),
            const SizedBox(height: 8),
            Text(_next(p), style: const TextStyle(color: Color(0xFFD9D5F2), fontSize: 13)),
          ]),
        ),
        Heading(tr('Hari ini', 'Today'), trailing: Text(tr('Ganti dalam ${left.inHours} jam ${left.inMinutes % 60} mnt', 'New in ${left.inHours} h ${left.inMinutes % 60} min'), style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
        for (final q in p.daily) Padding(padding: const EdgeInsets.only(bottom: 8), child: _QuestTile(q)),
        _Bonus(p),
        Heading(tr('Minggu ini', 'This week')),
        for (final q in p.weekly) Padding(padding: const EdgeInsets.only(bottom: 8), child: _QuestTile(q)),
        Heading(tr('Lencana', 'Badges'), trailing: Text(tr('${p.owned.length} dari ${badges.length}', '${p.owned.length} of ${badges.length}'), style: const TextStyle(fontSize: 13, color: AppColors.ink2))),
        Panel(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
          child: LayoutBuilder(
            builder: (_, c) => Wrap(children: [for (final b in badges) SizedBox(width: (c.maxWidth / 3).floorToDouble(), child: _BadgeTile(b))]),
          ),
        ),
      ]),
    );
  }

  static String _next(Progress p) {
    if (p.maxed) return tr('Level tertinggi. Kamu dan BOTJAH tak terpisahkan.', 'Top level. You and BOTJAH are inseparable.');
    final b = Backdrop.all.where((b) => b.level > p.level).firstOrNull, a = Aksesori.all.where((a) => a.level > p.level).firstOrNull;
    final (what, at) = a != null && (b == null || a.level <= b.level) ? (a.name, a.level) : b != null ? (tr('Latar ${b.name}', '${b.name} backdrop'), b.level) : ('', 0);
    return tr('${p.levelEnd - p.xp} XP lagi ke level ${p.level + 1}.${what.isEmpty ? '' : ' $what terbuka di level $at.'}', '${p.levelEnd - p.xp} XP to level ${p.level + 1}.${what.isEmpty ? '' : ' $what unlocks at level $at.'}');
  }
}

class _QuestTile extends StatelessWidget {
  final Quest q;
  const _QuestTile(this.q);

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), done = p.isDone(q), got = p.isClaimed(q), n = p.progressOf(q);
    final canSwap = !p.isWeekly(q) && !p.swapped && !done;
    return Panel(
      key: ValueKey('misi-${q.id}'),
      color: got ? const Color(0xFFF9FAFD) : AppColors.card,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: got ? AppColors.okBg : done ? AppColors.sunBg : AppColors.accentBg, borderRadius: BorderRadius.circular(15)),
          child: Icon(got ? Icons.check_rounded : actIcon(q.act), color: got ? AppColors.ok : done ? AppColors.ink : AppColors.accent, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.title, style: TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w700, color: got ? AppColors.ink2 : AppColors.ink)),
            const SizedBox(height: 5),
            if (got)
              Text(tr('Dapat ${q.xp} XP', 'Got ${q.xp} XP'), style: const TextStyle(fontSize: 13, color: AppColors.ok, fontWeight: FontWeight.w700))
            else
              Row(children: [
                Expanded(child: Bar(n / q.target, height: 7, color: done ? AppColors.sun : AppColors.accent)),
                const SizedBox(width: 8),
                Text('$n/${q.target}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink2)),
              ]),
          ]),
        ),
        const SizedBox(width: 8),
        if (done && !got)
          FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14)),
            onPressed: () => p.claim(q),
            child: Text('+${q.xp} XP'),
          )
        else if (!got) ...[
          Text('${q.xp} XP', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.ink2)),
          if (canSwap)
            IconButton(
              tooltip: tr('Tukar misi', 'Swap mission'),
              icon: const Icon(Icons.refresh_rounded, color: AppColors.ink3),
              onPressed: () => toast(context, p.swap(q) ? tr('Misi ditukar. Jatah tukar kembali besok.', 'Mission swapped. You can swap again tomorrow.') : tr('Tidak ada misi pengganti di kelompok ini.', 'No replacement mission in this group.')),
            ),
        ],
      ]),
    );
  }
}

class _Bonus extends StatelessWidget {
  final Progress p;
  const _Bonus(this.p);
  @override
  Widget build(BuildContext context) => Panel(
        color: AppColors.sunBg,
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(children: [
          const Icon(Icons.redeem_rounded, color: AppColors.ink),
          const SizedBox(width: 12),
          Expanded(child: Text(p.bonusClaimed ? tr('Bonus hari ini sudah diambil', 'Today\'s bonus collected') : tr('Bonus bila kelima misi selesai', 'Bonus when all five are done'), style: const TextStyle(fontWeight: FontWeight.w700))),
          if (p.allClaimed && !p.bonusClaimed)
            FilledButton(onPressed: p.claimBonus, child: const Text('+${Progress.allBonus} XP'))
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: p.bonusClaimed ? const Icon(Icons.check_rounded, color: AppColors.ok) : Text('${p.doneToday}/${p.daily.length}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
        ]),
      );
}

class _BadgeTile extends StatelessWidget {
  final Badge b;
  const _BadgeTile(this.b);
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>(), own = p.owned.contains(b.id);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => toast(context, own ? '${b.title}: ${b.how}' : '${b.how} (${p.badgeProgress(b)}/${b.target})', icon: b.icon),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(shape: BoxShape.circle, color: own ? AppColors.sun : AppColors.card2),
            child: Icon(b.icon, color: own ? AppColors.ink : const Color(0xFF9A96B5), size: 26),
          ),
          const SizedBox(height: 6),
          Text(b.title, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: own ? AppColors.ink : AppColors.ink2)),
          if (!own) Text('${p.badgeProgress(b)}/${b.target}', style: const TextStyle(fontSize: 12, color: AppColors.ink3)),
        ]),
      ),
    );
  }
}
