import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../services/permainan.dart';
import '../services/social.dart';
import '../theme.dart';
import '../widgets/ui.dart';

const _hands = [Icons.hexagon_rounded, Icons.content_cut_rounded, Icons.description_rounded];

/// Pilihan di tombol tambah pada obrolan teman.
void showPlay(BuildContext context, Friend f, {required VoidCallback voice}) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (sheet) {
        final s = context.read<Social>();
        void go(void Function() then) {
          Navigator.pop(sheet);
          if (!s.canPlay(f)) return toast(context, tr('${f.name} perlu memperbarui aplikasinya dulu. Minta dia membuka BOTJAH setelah diperbarui.', '${f.name} needs to update the app first. Ask them to open BOTJAH after updating.'));
          then();
        }

        final score = f.won + f.lost == 0 ? tr('Batu, gunting, kertas', 'Rock, scissors, paper') : tr('Skor: kamu ${f.won}, ${f.name} ${f.lost}', 'Score: you ${f.won}, ${f.name} ${f.lost}');
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('Main bareng ${f.name}', 'Play with ${f.name}'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              MenuGroup([
                MenuRow(Icons.sports_mma_rounded, tr('Suit', 'Rock paper scissors'), sub: score, onTap: () => go(() => _pickHand(context, f))),
                MenuRow(Icons.draw_rounded, tr('Tebak gambar', 'Guess the drawing'), sub: tr('Kamu menggambar, dia menebak', 'You draw, they guess'), onTap: () => go(() => Navigator.push(context, MaterialPageRoute(builder: (_) => DrawScreen(f.id))))),
                MenuRow(Icons.graphic_eq_rounded, tr('Kirim suara', 'Send voice'), sub: tr('Direkam lewat mic BOTJAH', 'Recorded with the BOTJAH mic'), onTap: () {
                  Navigator.pop(sheet);
                  voice();
                }),
              ]),
            ]),
          ),
        );
      },
    );

void _pickHand(BuildContext context, Friend f) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: double.infinity),
            Text(tr('Pilih tanganmu', 'Pick your hand'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            Text(tr('${f.name} baru melihatnya setelah ikut memilih.', '${f.name} sees it only after picking too.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink2)),
            const SizedBox(height: 16),
            _Hands(onPick: (h) {
              Navigator.pop(sheet);
              context.read<Social>().playSuit(f, h);
            }),
          ]),
        ),
      ),
    );

class _Hands extends StatelessWidget {
  const _Hands({required this.onPick});
  final void Function(int) onPick;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: AppColors.sunBg,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                key: ValueKey('tangan-$i'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => onPick(i),
                child: SizedBox(width: 72, height: 72, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(_hands[i], size: 28, color: AppColors.ink), const SizedBox(height: 4), Text(Suit.names[i], style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))])),
              ),
            ),
          ),
      ]);
}

/// Isi gelembung obrolan untuk permainan.
class GameBubble extends StatelessWidget {
  const GameBubble(this.m, this.f, {super.key});
  final SocialMsg m;
  final Friend f;
  @override
  Widget build(BuildContext context) => m.kind == 'suit' ? _suit(context) : _draw(context);

  static const _bold = TextStyle(fontWeight: FontWeight.w900), _small = TextStyle(fontSize: 14, color: AppColors.ink2);

  Widget _suit(BuildContext context) {
    final s = Suit.parse(m.text);
    if (!s.done) {
      if (m.me) return Row(mainAxisSize: MainAxisSize.min, children: [Icon(_hands[s.mine ?? 0], color: AppColors.ink), const SizedBox(width: 10), Flexible(child: Text(tr('Suit! Menunggu ${f.name} memilih', 'Your hand is set. Waiting for ${f.name}')))]);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('${f.name} sudah memilih. Giliranmu!', '${f.name} has picked. Your turn!'), style: _bold),
        const SizedBox(height: 8),
        FittedBox(child: _Hands(onPick: (h) => context.read<Social>().answerSuit(f, m, h))),
      ]);
    }
    Widget hand(int h, String who) => Column(children: [Icon(_hands[h], size: 32, color: AppColors.ink), Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small)]);
    return Column(children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 84, child: hand(s.mine!, tr('Kamu', 'You'))),
        const Text('vs', style: _small),
        SizedBox(width: 84, child: hand(s.theirs!, f.name)),
      ]),
      const SizedBox(height: 6),
      Text(switch (s.result) { 1 => tr('Kamu menang!', 'You win!'), 0 => tr('Seri', 'Draw'), _ => tr('${f.name} menang', '${f.name} wins') }, style: _bold),
    ]);
  }

  Widget _draw(BuildContext context) {
    final g = TebakGambar.parse(m.text), c = Coretan.parse(g.drawing), w = TebakGambar.wordOf(g.word);
    final wrong = g.guesses.where((x) => x != g.word).map(TebakGambar.wordOf).join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (c != null) SizedBox.square(dimension: 200, child: DrawingView(c)) else Text(tr('Gambar lama sudah dihapus', 'This old drawing was removed'), style: _small),
      const SizedBox(height: 8),
      if (m.me) ...[
        Text(w, style: _bold),
        Text(!g.done ? tr('Menunggu tebakan ${f.name}', 'Waiting for ${f.name} to guess') : g.solved ? tr('${f.name} menebak dengan benar!', '${f.name} got it right!') : tr('${f.name} menebak: $wrong', '${f.name} guessed: $wrong'), style: _small),
      ] else if (g.done) ...[
        Text(g.solved ? tr('Benar, $w!', 'Yes, $w!') : tr('Jawabannya $w', 'It was $w'), style: _bold),
      ] else ...[
        Text(wrong.isEmpty ? tr('Gambar apa ini?', 'What is this?') : tr('Bukan $wrong. Satu kesempatan lagi!', 'Not $wrong. One more try!'), style: _bold),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          for (final o in g.options(m.id))
            if (!g.guesses.contains(o))
              ActionChip(
                key: ValueKey('tebak-$o'),
                label: Text(TebakGambar.wordOf(o)),
                labelStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
                backgroundColor: AppColors.sunBg,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onPressed: () => context.read<Social>().guessDrawing(f, m, o),
              ),
        ]),
      ],
    ]);
  }
}

class DrawingView extends StatelessWidget {
  const DrawingView(this.c, {super.key, this.version = 0});
  final Coretan c;
  final int version; // naik tiap ada titik baru
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: RepaintBoundary(child: CustomPaint(painter: _Strokes(c, version), child: const SizedBox.expand())),
      );
}

class _Strokes extends CustomPainter {
  _Strokes(this.c, this.version);
  final Coretan c;
  final int version;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white);
    final k = s.width / 256;
    for (final (color, l) in c.lines) {
      final p = Paint()
        ..color = Coretan.colors[color]
        ..strokeWidth = 6 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(l.first.$1 * k, l.first.$2 * k);
      for (final (x, y) in l) {
        path.lineTo(x * k, y * k); // satu titik pun tetap tergambar
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Strokes o) => o.c != c || o.version != version;
}

class DrawScreen extends StatefulWidget {
  const DrawScreen(this.id, {super.key});
  final String id;
  @override
  State<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends State<DrawScreen> {
  final _rng = Random();
  late List<int> _choices = _three();
  final _marks = <int>[]; // jumlah garis sebelum tiap tarikan jari, untuk mengurungkan
  final _c = Coretan();
  int? _word;
  int _color = 0, _version = 0;

  List<int> _three() => (List.generate(TebakGambar.words.length, (i) => i)..shuffle(_rng)).take(3).toList();

  void _touch(Offset p, double size, {bool start = false}) => setState(() {
        final x = (p.dx / size * 255).round(), y = (p.dy / size * 255).round();
        if (start) {
          _marks.add(_c.lines.length);
          _c.start(_color, x, y);
        } else {
          _c.move(x, y);
        }
        _version++;
      });

  void _undo() => setState(() {
        _c.lines.length = _marks.removeLast();
        _version++;
      });

  void _send() {
    final s = context.read<Social>(), f = s.friends.where((f) => f.id == widget.id).firstOrNull;
    if (f != null) s.sendDrawing(f, _word!, _c);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final w = _word;
    return Scaffold(
      appBar: AppBar(title: Text(w == null ? tr('Mau gambar apa?', 'What will you draw?') : tr('Gambar: ${TebakGambar.wordOf(w)}', 'Draw: ${TebakGambar.wordOf(w)}'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: w == null ? _pick() : _board(),
          ),
        ),
      ),
    );
  }

  Widget _pick() => ListView(padding: const EdgeInsets.all(20), children: [
        for (final i in _choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FilledButton(key: ValueKey('kata-$i'), onPressed: () => setState(() => _word = i), child: Text(TebakGambar.wordOf(i))),
          ),
        TextButton(onPressed: () => setState(() => _choices = _three()), child: Text(tr('Kata lain', 'Other words'))),
      ]);

  Widget _board() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (_, box) => Semantics(
                    label: tr('Kertas gambar', 'Drawing paper'),
                    child: GestureDetector(
                      key: const ValueKey('kertas'),
                      onPanDown: (d) => _touch(d.localPosition, box.maxWidth, start: true),
                      onPanUpdate: (d) => _touch(d.localPosition, box.maxWidth),
                      child: DrawingView(_c, version: _version),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 24, child: _c.full ? Text(tr('Kertasnya penuh. Kirim, atau urungkan sedikit.', 'The paper is full. Send it, or undo a bit.'), style: const TextStyle(fontSize: 13, color: AppColors.pink, fontWeight: FontWeight.w700)) : null),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final (i, c) in Coretan.colors.indexed)
              Semantics(
                button: true,
                selected: i == _color,
                label: tr('Warna ${i + 1}', 'Color ${i + 1}'),
                child: GestureDetector(
                  onTap: () => setState(() => _color = i),
                  child: Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: i == _color ? AppColors.ink : Colors.transparent)),
                    child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            IconButton.filledTonal(tooltip: tr('Urungkan', 'Undo'), onPressed: _marks.isEmpty ? null : _undo, icon: const Icon(Icons.undo_rounded)),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: _c.lines.isEmpty ? null : _send, child: Text(tr('Kirim gambar', 'Send drawing')))),
          ]),
        ]),
      );
}
