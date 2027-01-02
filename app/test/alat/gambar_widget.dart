// Muka BOTJAH untuk widget layar depan: flutter test --no-pub --update-goldens test/alat/gambar_widget.dart
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/widgets/cat_face.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (n, m) in const [('senang', MoodType.happy), ('santai', MoodType.idle), ('lapar', MoodType.hungry), ('haus', MoodType.thirsty), ('tidur', MoodType.sleeping)]) {
    testWidgets(n, (t) async {
      t.view
        ..physicalSize = const Size(240, 240)
        ..devicePixelRatio = 1;
      await t.pumpWidget(Center(child: RepaintBoundary(key: const ValueKey('m'), child: ClipOval(child: ColoredBox(color: Colors.black, child: SizedBox.square(dimension: 240, child: CustomPaint(painter: CatFacePainter(m, null, 1))))))));
      await expectLater(find.byKey(const ValueKey('m')), matchesGoldenFile('../../android/app/src/main/res/drawable-nodpi/w_$n.png'));
    });
  }
}
