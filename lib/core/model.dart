import 'dart:math';
import 'dart:typed_data';
import 'package:image/image.dart' as im;

const sources = [
  'Camera',
  'WhatsApp',
  'Instagram',
  'Telegram',
  'Social Media',
  'Screenshots',
  'Downloads',
  'Documents',
  'Other',
];

String classify(String hint, {bool screenshot = false}) {
  final s = hint.toLowerCase();
  if (screenshot ||
      RegExp('screenshot|screen shot|screen_capture').hasMatch(s)) {
    return 'Screenshots';
  }
  if (RegExp(r'whatsapp|com\.whatsapp|[-_]wa\d{4}').hasMatch(s)) {
    return 'WhatsApp';
  }
  if (s.contains('instagram')) return 'Instagram';
  if (s.contains('telegram')) return 'Telegram';
  if (RegExp(
    'facebook|messenger|reddit|snapchat|pinterest|twitter|tiktok|discord|signalapp',
  ).hasMatch(s)) {
    return 'Social Media';
  }
  if (RegExp('scan|receipt|invoice|document').hasMatch(s)) return 'Documents';
  if (RegExp('download|chrome|firefox').hasMatch(s)) return 'Downloads';
  if (RegExp(r'camera|dcim/|\bpixel_|\bpxl_|\bdsc_|\bimg_\d{4}').hasMatch(s)) {
    return 'Camera';
  }
  return 'Other';
}

typedef Data = Map<String, dynamic>;

class Shot {
  final String id, name;
  final DateTime date;
  final int pixels;
  final bool system;
  final Data data;
  Shot(this.id, this.name, this.date, this.pixels, this.system, this.data);
  String get source => data['manual'] ?? data['source'] ?? 'Other';
  bool get heart => data['heart'] == true;
  bool get protected => heart || system;
  int get size => data['size'] ?? 0;
  String get day => date.toString().substring(0, 10);
  List get labels => data['labels'] ?? [];
  bool get blurry => data['sharp'] != null && data['sharp'] < 65;
  double get score =>
      (protected ? 100 : 0) +
      log(max(1, pixels)) +
      log(1 + (data['sharp'] ?? 0)) -
      (data['bias'] ?? 0);
  bool matches(String query) => '$name $source $day ${labels.join(" ")}'
      .toLowerCase()
      .contains(query.trim().toLowerCase());
}

Data measure(Uint8List bytes) {
  final input = im.decodeImage(bytes);
  if (input == null) return {};
  final sample = im.copyResize(
    input,
    width: 9,
    height: 8,
    interpolation: im.Interpolation.average,
  );
  var bits = '';
  for (int y = 0; y < 8; y++) {
    int b = 0;
    for (int x = 0; x < 8; x++) {
      b =
          (b << 1) +
          (sample.getPixel(x, y).luminance > sample.getPixel(x + 1, y).luminance
              ? 1
              : 0);
    }
    bits += b.toRadixString(16).padLeft(2, '0');
  }
  final a = im.copyResize(
    input,
    width: 128,
    height: 128,
    interpolation: im.Interpolation.average,
  );
  double sum = 0, sq = 0, light = 0;
  num at(int x, int y) => a.getPixel(x, y).luminance;
  for (int y = 1; y < 127; y++) {
    for (int x = 1; x < 127; x++) {
      final v = at(x, y);
      final d =
          4 * v - at(x - 1, y) - at(x + 1, y) - at(x, y - 1) - at(x, y + 1);
      sum += d;
      sq += d * d;
      light += v;
    }
  }
  const n = 126 * 126;
  return {
    'hash': bits,
    'sharp': sq / n - pow(sum / n, 2),
    'bias': (light / n - 128).abs() / 64,
  };
}

int distance(String a, String b) {
  int count = 0;
  for (int i = 0; i < 16; i++) {
    var d = int.parse(a[i], radix: 16) ^ int.parse(b[i], radix: 16);
    while (d > 0) {
      count++;
      d &= d - 1;
    }
  }
  return count;
}

// Four bands give every pair within three bit flips a shared lookup key.
List<List<Shot>> groups(Iterable<Shot> photos, {required bool exact}) {
  final buckets = <String, List<List<Shot>>>{};
  final result = <List<Shot>>[];
  for (final p in photos) {
    final String? key = p.data[exact ? 'sha' : 'hash'];
    if (key == null || key.isEmpty) continue;
    final keys = exact
        ? [key]
        : [for (int i = 0; i < 16; i += 4) '$i-${key.substring(i, i + 4)}'];
    List<Shot>? match;
    for (final k in keys) {
      for (final g in buckets[k] ?? <List<Shot>>[]) {
        if (exact || distance(key, g.first.data['hash']) <= 3) {
          match = g;
          break;
        }
      }
      if (match != null) break;
    }
    if (match == null) {
      match = [p];
      result.add(match);
      for (final k in keys) {
        (buckets[k] ??= []).add(match);
      }
    } else {
      match.add(p);
    }
  }
  result.removeWhere(
    (g) =>
        g.length < 2 ||
        (!exact &&
            g.first.data['sha'] != null &&
            g.every((p) => p.data['sha'] == g.first.data['sha'])),
  );
  for (final g in result) {
    g.sort((a, b) => b.score.compareTo(a.score));
  }
  return result;
}

String space(int bytes) => bytes >= 1073741824
    ? '${(bytes / 1073741824).toStringAsFixed(2)} GB'
    : '${(bytes / 1048576).toStringAsFixed(1)} MB';
