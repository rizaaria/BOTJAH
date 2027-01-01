import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/performa.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:botjah_app/widgets/cat_face.dart';
import 'package:botjah_app/widgets/still_paint.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Berapa kali per detik HP diminta menggambar selama 8 detik (dua putaran kedip).
Future<double> frames(WidgetTester t) async {
  var n = 0;
  for (var i = 0; i < 480; i++) {
    await t.binding.delayed(const Duration(microseconds: 16667));
    if (t.binding.hasScheduledFrame) {
      n++;
      await t.pump();
    }
  }
  return n / 8;
}

void main() {
  setUp(() => Performa.light = false);
  tearDown(() => Performa.light = true);
  Widget app(Widget c, {bool still = false}) => MaterialApp(home: Builder(builder: (x) => MediaQuery(data: MediaQuery.of(x).copyWith(disableAnimations: still), child: Center(child: c))));

  testWidgets('diam: jarang menggambar, badan 3D tersimpan sebagai gambar', (t) async {
    await t.runAsync(() => Mesh.load('klasik', 'kucing'));
    await t.pumpWidget(app(const Botjah3D(color: 'krem', mood: MoodType.idle, size: 300)));
    await t.pump(const Duration(seconds: 1));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    expect(t.state<StillPaintState>(find.byType(StillPaint)).image, isNotNull);
    expect(await frames(t), lessThan(22));
    Performa.light = true;
    expect(await frames(t), lessThan(12));
  });

  testWidgets('berhenti saat aplikasi ditutup atau animasi HP dimatikan', (t) async {
    await t.pumpWidget(app(const CatFace(mood: MoodType.idle, size: 100)));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    double jam() => t.widgetList<CustomPaint>(find.byType(CustomPaint)).map((x) => x.painter).whereType<CatFacePainter>().single.anim!.value;
    final awal = jam();
    await t.binding.delayed(const Duration(seconds: 2));
    final jalan = jam() != awal;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(jalan, isFalse);
    expect(await frames(t), greaterThan(10));
    await t.pumpWidget(app(const CatFace(mood: MoodType.idle, size: 100), still: true));
    await t.pump();
    expect(await frames(t), 0);
  });

  testWidgets('diputar lalu dilepas: kembali menghadap depan dan berhenti', (t) async {
    await t.runAsync(() => Mesh.load('klasik', 'kucing'));
    await t.pumpWidget(app(const Botjah3D(color: 'krem', mood: MoodType.idle, size: 300), still: true));
    await t.fling(find.byType(Botjah3D), const Offset(120, 0), 900);
    final s = t.state<Botjah3DState>(find.byType(Botjah3D));
    await t.pump(const Duration(milliseconds: 16));
    expect(s.yaw, isNot(0));
    for (var i = 0; i < 400; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    expect((s.pitch, t.binding.hasScheduledFrame), (Botjah3DState.restPitch, false));
  });
}
