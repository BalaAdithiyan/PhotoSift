import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import '../core/model.dart';

class Store extends GeneratedDatabase {
  Store([QueryExecutor? executor])
    : super(
        executor ??
            LazyDatabase(() async {
              final dir = await getApplicationSupportDirectory();
              return NativeDatabase.createInBackground(
                File('${dir.path}/gallery.db'),
              );
            }),
      );
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo> get allTables => [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE entries (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
      );
    },
  );
  Future<Map<String, Data>> readAll() async => {
    for (final row in await customSelect('SELECT * FROM entries').get())
      row.read<String>('k'): jsonDecode(row.read<String>('v')) as Data,
  };
  Future<void> save(String key, Data value) => saveRaw(key, jsonEncode(value));
  Future<void> saveRaw(String key, String value) => customStatement(
    'INSERT OR REPLACE INTO entries VALUES (?,?)',
    [key, value],
  );
}
