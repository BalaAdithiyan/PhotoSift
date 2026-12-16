import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:local_auth/local_auth.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import '../database/store.dart';
import '../core/model.dart';

final library = ChangeNotifierProvider((ref) => Library(Store())..boot());
const channel = MethodChannel('photosift');
const access = PermissionRequestOption(
  androidPermission: AndroidPermission(
    type: RequestType.image,
    mediaLocation: false,
  ),
);

Future<Uint8List?> preview(AssetEntity asset, int side) async {
  try {
    if (Platform.isIOS && !await asset.isLocallyAvailable(isOrigin: true)) {
      return null;
    }
    return await asset.thumbnailDataWithSize(
      ThumbnailSize.square(side),
      quality: 88,
    );
  } catch (_) {
    return null;
  }
}

class Library extends ChangeNotifier {
  Library(this.db);
  final Store db;
  Future<Uint8List?> thumbnail(Shot p, int side) async {
    final asset = assets[p.id];
    return asset == null ? null : preview(asset, side);
  }

  final auth = LocalAuthentication();
  Map<String, Data> records = {};
  Data state = {};
  Map<String, Shot> items = {};
  Map<String, AssetEntity> assets = {};
  bool ready = false,
      locked = false,
      authing = false,
      loading = false,
      limited = false,
      allowed = false,
      active = true,
      deleting = false;
  String status = '';
  int revision = 0;
  bool get lockEnabled => state['lock'] == true;
  List get queue => state['queue'] ??= [];
  List get history => state['history'] ??= [];
  Data get stamps => state['stamps'] ??= <String, dynamic>{};
  List get tray => state['tray'] ??= [];
  List<Shot> get pending => tray
      .map((id) => items[id])
      .whereType<Shot>()
      .where((p) => !p.protected)
      .toList();
  Shot? get current => queue.isEmpty ? null : items[queue.first];
  bool get session => state['total'] != null;
  Future<void> boot() async {
    records = await db.readAll();
    state = records.remove('@session') ?? {};
    locked = lockEnabled;
    ready = true;
    notifyListeners();
    if (!locked) await refresh();
  }

  Future<bool> authenticate() async {
    if (authing) return false;
    authing = true;
    try {
      return await auth.authenticate(
        localizedReason: 'Unlock PhotoSift',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    } finally {
      authing = false;
    }
  }

  void pause() {
    active = false;
    if (lockEnabled && !authing) {
      locked = true;
      notifyListeners();
    }
  }

  Future<void> resume() async {
    active = true;
    if (ready && !locked && !authing && !deleting && !loading) await refresh();
  }

  Future<void> refresh({bool request = false}) async {
    if (loading || locked) return;
    loading = true;
    final token = ++revision;
    status = 'Reading library…';
    notifyListeners();
    try {
      final permission = request
          ? await PhotoManager.requestPermissionExtend(requestOption: access)
          : await PhotoManager.getPermissionState(requestOption: access);
      allowed = permission.hasAccess;
      limited = permission == PermissionState.limited;
      if (!allowed) {
        items = {};
        assets = {};
        status = '';
        return;
      }
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
        filterOption: FilterOptionGroup(
          orders: [
            const OrderOption(type: OrderOptionType.createDate, asc: false),
          ],
          imageOption: const FilterOption(needTitle: true),
        ),
      );
      final next = <String, Shot>{};
      final media = <String, AssetEntity>{};
      if (paths.isNotEmpty) {
        final path = paths.first;
        final count = await path.assetCountAsync;
        for (int start = 0; start < count; start += 250) {
          final batch = await path.getAssetListPaged(
            page: start ~/ 250,
            size: 250,
          );
          for (final a in batch) {
            final name = a.title ?? 'Photo';
            final stamp = '${a.modifiedDateSecond}:${a.width}:${a.height}';
            final d = records[a.id] ??= {};
            if (d['stamp'] != stamp) {
              d.removeWhere(
                (k, v) =>
                    !['heart', 'manual', 'labels', 'reviewed'].contains(k),
              );
              d['stamp'] = stamp;
            }
            d['source'] ??= classify('${a.relativePath} $name');
            next[a.id] = Shot(
              a.id,
              name,
              a.createDateTime,
              a.width * a.height,
              a.isFavorite,
              d,
            );
            media[a.id] = a;
          }
          if (items.isEmpty || identical(items, next)) {
            items = next;
            assets = media;
            status = 'Reading ${next.length} of $count';
            notifyListeners();
          }
        }
      }
      items = next;
      assets = media;
      queue.removeWhere((id) => items[id]?.protected != false);
      reconcileTray();
      await persist();
      status = '';
      if (active && !locked) scan(token);
    } catch (_) {
      status = 'Library unavailable. Check access and refresh.';
      items = {};
      assets = {};
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void reconcileTray() {
    tray.removeWhere(
      (id) =>
          items[id]?.protected != false ||
          !stamps.containsKey(id) ||
          stamps[id] != items[id]?.data['stamp'],
    );
    final remaining = tray.toSet();
    stamps.removeWhere((id, _) => !remaining.contains(id));
    history.removeWhere(
      (h) =>
          !items.containsKey(h['id']) ||
          (h['action'] == 'Remove' && !remaining.contains(h['id'])),
    );
  }

  Future<void> scan(int token) async {
    final battery = Battery();
    int done = 0;
    for (final p in items.values) {
      if (token != revision || !active || locked) return;
      if (p.data['sha'] != null && p.data['hash'] != null) continue;
      try {
        if (done % 20 == 0) {
          if (await battery.batteryLevel < 16 &&
              await battery.batteryState == BatteryState.discharging) {
            status = 'Scan paused • low battery';
            notifyListeners();
            return;
          }
          status = 'Analyzing on device • ${done + 1}';
          notifyListeners();
        }
        done++;
        final image = await preview(assets[p.id]!, 640);
        if (image == null) continue;
        final extra = await channel.invokeMapMethod<String, dynamic>(
          'inspect',
          {'image': image, 'id': p.id},
        );
        final result = await compute(measure, image);
        if (token != revision) return;
        p.data.addAll(result);
        if (extra != null) {
          p.data['source'] = classify(
            '${extra.remove('hint')} ${p.name}',
            screenshot: extra.remove('screen') == true,
          );
          p.data.addAll(extra);
        }
        await db.save(p.id, p.data);
      } catch (_) {
        continue;
      }
    }
    if (token == revision) {
      status = '';
      notifyListeners();
    }
  }

  Future<void> persist([Shot? p]) {
    final snapshot = jsonEncode(state);
    final values = p == null ? null : jsonEncode(p.data);
    notifyListeners();
    return db.transaction(() async {
      if (p != null) await db.saveRaw(p.id, values!);
      await db.saveRaw('@session', snapshot);
    });
  }

  void edit(Shot p) {
    if (p.protected) {
      tray.remove(p.id);
      queue.remove(p.id);
    }
    history.removeWhere((h) => h['id'] == p.id);
    persist(p);
  }

  void start(Iterable<Shot> list, String title) {
    final pendingIds = tray.toSet();
    state['queue'] = list
        .where((p) => !p.protected && !pendingIds.contains(p.id))
        .map((p) => p.id)
        .toList();
    state['history'] = [];
    state['total'] = queue.length;
    state['title'] = title;
    persist();
  }

  void decide(String action) {
    final p = current;
    if (p == null || p.protected || deleting) return;
    queue.removeAt(0);
    history.add({'id': p.id, 'action': action, 'previous': p.data['reviewed']});
    if (action == 'Remove') {
      tray.add(p.id);
      stamps[p.id] = p.data['stamp'];
    }
    if (action == 'Favorite') p.data['heart'] = true;
    if (action != 'Skip') p.data['reviewed'] = true;
    HapticFeedback.selectionClick();
    persist(p);
  }

  void undo() {
    if (history.isEmpty) return;
    final h = history.removeLast();
    final p = items[h['id']];
    if (p != null) {
      if (h['action'] == 'Favorite') p.data['heart'] = false;
      p.data['reviewed'] = h['previous'];
      tray.remove(p.id);
      if (!p.protected) queue.insert(0, p.id);
    }
    persist(p);
  }

  void restore(Shot p) {
    tray.remove(p.id);
    p.data.remove('reviewed');
    edit(p);
  }

  Future<String> trash(List<String> ids) async {
    if (deleting || ids.isEmpty) return 'Nothing selected';
    deleting = true;
    notifyListeners();
    try {
      for (final id in ids) {
        final a = await AssetEntity.fromId(id);
        if (a == null ||
            a.isFavorite ||
            items[id]?.protected != false ||
            !tray.contains(id) ||
            stamps[id] != items[id]?.data['stamp'] ||
            a.modifiedDateSecond != assets[id]?.modifiedDateSecond) {
          return 'Library changed. Review your selection again.';
        }
      }
      if (locked || !active) return 'Unlock to continue';
      final ok = await channel.invokeMethod<bool>('trash', ids);
      if (ok != true) return 'Canceled. Check the review tray.';
      await refresh();
      if (!allowed ||
          !active ||
          locked ||
          status.startsWith('Library unavailable')) {
        return 'Check your library to verify the result.';
      }
      final removed = ids.where((id) => !items.containsKey(id)).toSet();
      history.removeWhere((h) => removed.contains(h['id']));
      tray.removeWhere(removed.contains);
      await persist();
      return '${removed.length} of ${ids.length} no longer in the gallery';
    } catch (_) {
      return 'Could not verify deletion. Refresh and review again.';
    } finally {
      deleting = false;
      notifyListeners();
    }
  }

  Future<bool> share(Iterable<Shot> photos, Rect origin) async {
    try {
      final files = <XFile>[];
      for (final p in photos) {
        final a = assets[p.id]!;
        if (Platform.isIOS && !await a.isLocallyAvailable(isOrigin: true)) {
          return false;
        }
        final f = await a.file;
        if (f == null) return false;
        files.add(XFile(f.path));
      }
      if (locked) return false;
      await SharePlus.instance.share(
        ShareParams(files: files, sharePositionOrigin: origin),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
