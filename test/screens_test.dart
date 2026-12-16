import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:photosift/core/model.dart';
import 'package:photosift/database/store.dart';
import 'package:photosift/main.dart';
import 'package:photosift/services/library.dart';
import 'package:image/image.dart' as im;

class Sample extends Library {
  Sample() : super(Store(NativeDatabase.memory())) {
    ready = allowed = true;
    for (int i = 0; i < 240; i++) {
      items['$i'] = Shot(
        '$i',
        'Sample $i',
        DateTime(2024, 7, 16),
        12000000,
        false,
        {'size': 3500000, 'source': sources[i % 6], 'sha': '${i ~/ 2}'},
      );
    }
  }
  static final sky = im.Image(width: 400, height: 580);
  static Uint8List drawing() {
    for (int y = 0; y < 580; y++) {
      im.drawLine(
        sky,
        x1: 0,
        y1: y,
        x2: 399,
        y2: y,
        color: im.ColorRgb8(100 + y ~/ 3, 166 + y ~/ 8, 197 - y ~/ 6),
      );
    }
    im.fillCircle(
      sky,
      x: 260,
      y: 220,
      radius: 56,
      color: im.ColorRgb8(255, 234, 167),
    );
    for (int i = 0; i < 3; i++) {
      final points = [
        (0, 240 + i * 88),
        (85, 310 + i * 80),
        (210, 206 + i * 115),
        (290, 280 + i * 96),
        (400, 185 + i * 110),
      ];
      for (int x = 0; x < 400; x++) {
        final k = points.indexWhere((a) => a.$1 > x);
        final a = points[k - 1], b = points[k];
        final y = a.$2 + ((b.$2 - a.$2) * (x - a.$1) / (b.$1 - a.$1)).round();
        im.drawLine(
          sky,
          x1: x,
          y1: y,
          x2: x,
          y2: 579,
          color: im.ColorRgb8(65 - 25 * i, 137 - 32 * i, 133 - 28 * i),
        );
      }
    }
    return im.encodePng(sky);
  }

  static final png = drawing();
  @override
  Future<Uint8List?> thumbnail(Shot p, int side) async => png;
}

void main() {
  testWidgets('Browse home and swipe safely, then undo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    const font = String.fromEnvironment('SCREEN_FONT');
    if (font.isNotEmpty) {
      await tester.runAsync(() async {
        final loader = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(File(font).readAsBytesSync())),
          );
        await loader.load();
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await icons.load();
      });
    }
    final key = GlobalKey();
    Future<void> capture(String name) async {
      if (font.isEmpty) return;
      final layer =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await layer.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('website/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    final l = Sample();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [library.overrideWith((_) => l)],
        child: RepaintBoundary(key: key, child: const PhotoSift()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Smart collections'), findsOneWidget);
    await capture('home');
    await tester.tap(find.text('Start smart cleanup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily 20'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pumpAndSettle();
    await capture('review');
    await tester.drag(find.byType(Picture), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(l.pending.length, 1);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(l.pending, isEmpty);
    await tester.drag(find.byType(Picture), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(l.items['0']!.heart, isTrue);
  });
}
