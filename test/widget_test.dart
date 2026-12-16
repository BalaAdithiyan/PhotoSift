import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:photosift/core/model.dart';
import 'package:photosift/database/store.dart';
import 'package:photosift/services/library.dart';
import 'package:image/image.dart' as im;

Shot shot(int i) => Shot('$i', 'photo$i.jpg', DateTime(2025), 1000, false, {});
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'modified, inaccessible and newly protected assets leave the tray',
    () async {
      final store = Store(NativeDatabase.memory());
      final l = Library(store);
      final photos = List.generate(4, shot);
      l.items = {for (final p in photos) p.id: p};
      l.start(photos, 'Test');
      for (final _ in photos) {
        l.decide('Remove');
      }
      photos[0].data['stamp'] = 'changed';
      l.items.remove('1');
      photos[2].data['heart'] = true;
      l.reconcileTray();
      expect(l.tray, ['3']);
      expect(l.history.length, 1);
      await l.persist();
      await store.close();
    },
  );
  test('source recognition and uncertain fallback', () {
    expect(classify('IMG-20250304-WA0055.jpg'), 'WhatsApp');
    expect(classify('DCIM/Camera'), 'Camera');
    expect(classify('org.telegram.messenger'), 'Telegram');
    expect(classify('Instagram'), 'Instagram');
    expect(classify('Screenshot_08.jpg'), 'Screenshots');
    expect(classify('file.jpg'), 'Other');
  });
  test('pixel analysis and near matches', () {
    final a = shot(0), b = shot(1);
    a.data.addAll(
      measure(
        Uint8List.fromList(im.encodeJpg(im.Image(width: 200, height: 200))),
      ),
    );
    b.data['hash'] = '0000000000000001';
    expect(groups([a, b], exact: false).single.length, 2);
    expect(groups([a, b], exact: true), isEmpty);
  });
  for (final size in [100, 10000, 50000]) {
    test('group $size metadata records', () {
      final list = List.generate(size, shot);
      for (final p in list) {
        p.data['sha'] = p.id;
      }
      list.last.data['sha'] = '0';
      expect(groups(list, exact: true).single.length, 2);
    });
  }
  test('review persists, protects favorites, undoes and restores', () async {
    final db = Store(NativeDatabase.memory());
    final l = Library(db);
    final list = List.generate(4, shot);
    list.first.data['heart'] = true;
    l.items = {for (final p in list) p.id: p};
    l.start(list, 'Test');
    expect(l.current?.id, '1');
    l.decide('Remove');
    expect(l.pending.single.id, '1');
    l.undo();
    expect(l.pending, isEmpty);
    l.decide('Favorite');
    l.decide('Remove');
    l.restore(list[2]);
    await l.persist();
    final data = await db.readAll();
    expect(data['1']?['heart'], true);
    expect(data['@session']?['queue'], ['3']);
    expect(data['@session']?['tray'], isEmpty);
    await db.close();
  });
}
