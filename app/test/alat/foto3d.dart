// Gambar BOTJAH 3D dari beberapa arah: flutter test --update-goldens test/alat/foto3d_test.dart
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => testWidgets('foto', (t) async {
      t.view.physicalSize = const Size(1600, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final k = [for (var i = 0; i < 8; i++) GlobalKey<Botjah3DState>()];
      const p = [('krem', 'klasik', 'kucing'), ('oren', 'mungil', 'kucing'), ('abu', 'beruang', 'beruang'), ('hitam', 'lancip', 'kucing'), ('putih', 'kelinci', 'kelinci'), ('krem', 'klasik', 'kucing'), ('oren', 'klasik', 'kucing'), ('putih', 'kelinci', 'kelinci')];
      await t.runAsync(() => Future.wait([for (final x in p) Mesh.load(x.$2, x.$3)]));
      await t.pumpWidget(MaterialApp(
          home: ColoredBox(
              color: const Color(0xFFDCE8FF),
              child: Wrap(children: [for (var i = 0; i < 8; i++) Botjah3D(key: k[i], size: 400, freeTurn: true, color: p[i].$1, ears: p[i].$2, tail: p[i].$3, mood: MoodType.values[i])]))));
      await t.pump();
      const a = [(0.0, .1), (.6, .15), (-1.0, .3), (1.6, .1), (0.3, .7), (3.1, .2), (2.3, .3), (-2.4, .4)];
      for (var i = 0; i < 8; i++) {
        k[i].currentState!.look(a[i].$1, a[i].$2);
      }
      final sw = Stopwatch()..start();
      await t.pump(const Duration(milliseconds: 20));
      print('8 gambar: ${sw.elapsedMilliseconds} ms');
      await expectLater(find.byType(Wrap), matchesGoldenFile('foto3d.png'));
      await t.pumpWidget(const SizedBox());
    });
