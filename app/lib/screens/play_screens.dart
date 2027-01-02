import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/botjah_device.dart';
import '../services/botjah_link.dart';
import '../services/progress.dart';
import '../services/updates.dart';
import '../theme.dart';
import '../widgets/backdrop_box.dart';
import '../widgets/botjah_3d.dart';
import '../widgets/cat_face.dart';
import '../widgets/ui.dart';
import '../lang.dart';

/// HP jadi teman di meja: BOTJAH besar dan jam.
class DeskScreen extends StatefulWidget {
  const DeskScreen({super.key});
  @override
  State<DeskScreen> createState() => _DeskScreenState();
}

class _DeskScreenState extends State<DeskScreen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<Progress>().record(Act.desk));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<Updates>(); // latar tambahan bisa datang belakangan
    final d = context.watch<BotjahDevice>(), l = context.watch<BotjahLink>(), b = Backdrop.of(d.scene), now = DateTime.now();
    final p = context.read<Progress>(), fg = d.faceOnly || b.dark ? Colors.white : AppColors.ink;
    String two(int v) => v.toString().padLeft(2, '0');
    return Scaffold(
      body: BackdropBox(
        d.faceOnly ? Backdrop(tr('Hitam', 'Black'), 1, Colors.black, Colors.black, Colors.black) : b,
        child: SafeArea(
          child: LayoutBuilder(builder: (_, c) {
            final s = min(c.maxWidth, c.maxHeight * .62), wide = c.maxWidth > c.maxHeight;
            final size = wide ? min(c.maxHeight * .92, c.maxWidth * .55) : s;
            void pet() {
              if (!l.demo) l.pet();
              p.record(Act.pet);
            }

            final bot = d.faceOnly
                ? GestureDetector(
                    onTap: () {
                      if (l.demo) l.virtual.pet();
                      pet();
                    },
                    child: CatFace(mood: d.mood, size: size * .96))
                : Botjah3D(color: d.bodyColor, ears: d.ears, tail: d.tail, hat: d.hat, outfit: d.outfit, mood: d.mood, size: size, freeTurn: true, virtual: l.demo ? l.virtual : null, floor: b.floor, onPet: pet, onEar: (_) => p.record(Act.earTap));
            final clock = Text('${two(now.hour)}:${two(now.minute)}', style: TextStyle(shadows: d.faceOnly ? null : b.glow, fontSize: 76, height: 1, fontWeight: FontWeight.w900, color: fg));
            return Stack(children: [
              Center(child: wide ? Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [bot, clock]) : Column(mainAxisAlignment: MainAxisAlignment.center, children: [clock, bot])),
              Positioned(right: 8, top: 8, child: IconButton(tooltip: tr('Tutup', 'Close'), icon: Icon(Icons.close_rounded, color: fg), onPressed: () => Navigator.pop(context))),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Sesi fokus: BOTJAH ikut tenang sampai waktunya habis.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});
  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  int _minutes = 15;
  DateTime? _end;
  Timer? _t;
  bool _done = false;

  Duration get _left => _end == null ? Duration(minutes: _minutes) : _end!.difference(DateTime.now());

  void _start() {
    setState(() {
      _done = false;
      _end = DateTime.now().add(Duration(minutes: _minutes));
    });
    _t = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_left > Duration.zero) return setState(() {});
      _t?.cancel();
      HapticFeedback.heavyImpact();
      context.read<Progress>().record(Act.focus);
      final l = context.read<BotjahLink>();
      if (l.isConnected) l.notifyMessage(tr('Fokus', 'Focus'), tr('$_minutes menit selesai!', '$_minutes minutes done!'));
      setState(() {
        _end = null;
        _done = true;
      });
    });
  }

  void _stop() {
    _t?.cancel();
    setState(() => _end = null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = _end != null, l = _left, n = context.select<Progress, int>((p) => p.count(Act.focus));
    final sec = max(0, (l.inMilliseconds / 1000).ceil());
    return PopScope(
      canPop: !on,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (await confirm(context, title: tr('Berhenti fokus?', 'Stop focusing?'), body: tr('Sesi yang belum selesai tidak dihitung.', 'An unfinished session does not count.'), ok: tr('Berhenti', 'Stop'))) {
          _stop();
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(tr('Fokus bareng', 'Focus together'))),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              SizedBox.square(
                dimension: 250,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(child: CircularProgressIndicator(value: on ? 1 - sec / (_minutes * 60) : _done ? 1 : 0, strokeWidth: 12, strokeCap: StrokeCap.round, color: AppColors.teal, backgroundColor: AppColors.tealBg)),
                  ClipOval(child: CatFace(mood: _done ? MoodType.veryHappy : on ? MoodType.sleepy : MoodType.idle, size: 206)),
                ]),
              ),
              const SizedBox(height: 24),
              Text('${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 56, height: 1, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(_done ? tr('Selesai! Sesi ke-$n hari ini.', 'Done! Session $n today.') : on ? tr('Taruh HP-nya. Biarkan halaman ini terbuka.', 'Put your phone down. Keep this page open.') : tr('Pilih lama sesinya', 'Choose a session length'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)),
              const SizedBox(height: 20),
              if (!on) ...[
                SegmentedButton<int>(
                  segments: [ButtonSegment(value: 5, label: Text(tr('5 mnt', '5 min'))), ButtonSegment(value: 15, label: Text(tr('15 mnt', '15 min'))), ButtonSegment(value: 25, label: Text(tr('25 mnt', '25 min')))],
                  selected: {_minutes},
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(selectedBackgroundColor: AppColors.ink, selectedForegroundColor: Colors.white, minimumSize: const Size(80, 48)),
                  onSelectionChanged: (s) => setState(() {
                    _minutes = s.first;
                    _done = false;
                  }),
                ),
                const SizedBox(height: 20),
                FilledButton(onPressed: _start, child: Text(tr('Mulai', 'Start'))),
              ] else
                OutlinedButton(onPressed: _stop, child: Text(tr('Hentikan', 'Stop'))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Tebak ekspresi: 5 muka, 4 pilihan.
class GuessScreen extends StatefulWidget {
  const GuessScreen({super.key, this.seed});
  final int? seed;
  @override
  State<GuessScreen> createState() => GuessScreenState();
}

class GuessScreenState extends State<GuessScreen> {
  static const rounds = 5;
  static const _faces = [
    MoodType.happy, MoodType.sad, MoodType.angry, MoodType.annoyed, MoodType.dizzy, MoodType.confused, MoodType.sleeping,
    MoodType.love, MoodType.wink, MoodType.shy, MoodType.surprised, MoodType.hungry,
  ];
  late final _r = Random(widget.seed);
  late List<MoodType> _deck;
  late List<MoodType> _choices;
  int _i = 0, score = 0;
  MoodType? _picked;
  Timer? _next;

  MoodType get answer => _deck[_i];
  bool get _over => _i >= rounds;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _begin() {
    _deck = ([..._faces]..shuffle(_r)).take(rounds).toList();
    _i = score = 0;
    _deal();
  }

  void _deal() {
    _picked = null;
    _choices = [answer, ...([..._faces]..remove(answer)..shuffle(_r)).take(3)]..shuffle(_r);
  }

  void _pick(MoodType m) {
    if (_picked != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _picked = m;
      if (m == answer) score++;
    });
    _next = Timer(const Duration(milliseconds: 1100), () {
      setState(() {
        _i++;
        if (!_over) _deal();
      });
      if (!_over) return;
      final p = context.read<Progress>()..record(Act.guess);
      if (score == rounds) p.record(Act.guessPerfect);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Tebak ekspresi', 'Guess the face'))),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _over ? _result() : _round()),
          ),
        ),
      );

  List<Widget> _round() => [
        Row(children: [
          for (var i = 0; i < rounds; i++) Expanded(child: Container(height: 8, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: i < _i ? AppColors.accent : i == _i ? AppColors.sun : AppColors.card2))),
        ]),
        const SizedBox(height: 24),
        Center(child: ClipOval(child: CatFace(key: ValueKey(_i), mood: answer, size: 240))),
        const SizedBox(height: 18),
        Text(tr('BOTJAH lagi kenapa?', 'How is BOTJAH feeling?'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        for (final m in _choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              key: ValueKey('jawab-${m.name}'),
              color: _picked == null ? AppColors.card : m == answer ? AppColors.okBg : m == _picked ? AppColors.pinkBg : AppColors.card,
              onTap: () => _pick(m),
              child: Row(children: [
                Expanded(child: Text(BotjahDevice.moodName(m), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                if (_picked != null && m == answer) const Icon(Icons.check_rounded, color: AppColors.ok) else if (m == _picked) const Icon(Icons.close_rounded, color: AppColors.pink),
              ]),
            ),
          ),
      ];

  List<Widget> _result() => [
        Center(child: ClipOval(child: CatFace(mood: score == rounds ? MoodType.love : score > 2 ? MoodType.happy : MoodType.confused, size: 200))),
        const SizedBox(height: 20),
        Text(tr('$score dari $rounds benar', '$score of $rounds correct'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        Text(score == rounds ? tr('Kamu paham BOTJAH luar dalam.', 'You know BOTJAH inside out.') : score > 2 ? tr('Lumayan peka juga kamu.', 'You are quite observant.') : tr('Yuk kenalan lagi sama mukanya.', 'Time to get to know that face again.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)),
        const SizedBox(height: 24),
        FilledButton(onPressed: () => setState(_begin), child: Text(tr('Main lagi', 'Play again'))),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Selesai', 'Done'))),
      ];
}
