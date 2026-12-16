import 'dart:io';
import 'dart:math';
import 'package:image/image.dart';

void main() {
  final icon = Image(width: 1024, height: 1024);
  final base = ColorRgb8(0, 78, 69);
  final mint = ColorRgb8(210, 250, 136);
  fill(icon, color: base);
  for (int i = 0; i < 6; i++) {
    final angle = i * pi / 3;
    for (int step = 0; step <= 155; step++) {
      final dx = (step - 75) * .88, dy = 238.0;
      fillCircle(
        icon,
        x: (512 + dx * cos(angle) - dy * sin(angle)).round(),
        y: (512 + dy * cos(angle) + dx * sin(angle)).round(),
        radius: 81,
        color: i == 0 ? ColorRgb8(255, 224, 142) : mint,
      );
    }
  }
  fillCircle(icon, x: 512, y: 512, radius: 119, color: base);
  fillCircle(icon, x: 512, y: 512, radius: 70, color: ColorRgb8(252, 255, 243));
  void save(String path, int side) => File(path).writeAsBytesSync(
    encodePng(
      copyResize(icon, width: side, interpolation: Interpolation.average),
    ),
  );
  for (final dir in [
    'android/app/src/main/res',
    'ios/Runner/Assets.xcassets/AppIcon.appiconset',
  ]) {
    for (final file in Directory(
      dir,
    ).listSync(recursive: true).whereType<File>()) {
      if (file.path.endsWith('ic_launcher.png') ||
          file.path.endsWith('.png') && dir.startsWith('ios')) {
        save(file.path, decodePng(file.readAsBytesSync())!.width);
      }
    }
  }
  save('website/icon.png', 192);
}
