import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/guide.dart';
import '../models/title_entry.dart';

typedef Shelf = Map<TitleEntry, String>;

abstract class Library {
  Future<Shelf> load();
  Future<List<TitleEntry>> recent();
  Future<void> put(TitleEntry item, String? state);
  Future<Lookup?> cached(String query, {bool stale = false});
  Future<void> cache(String query, Guide guide);
  Future<void> clearCache();
}

class SqlLibrary implements Library {
  Database? _db;
  Future<Database> database() async {
    return _db ??= await openDatabase(
      'reelbeli.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE shelf (
          seq INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT NOT NULL UNIQUE,
          state TEXT NOT NULL CHECK (state IN ('saved','watched')),
          snapshot TEXT)''');
        await db.execute('''CREATE TABLE lookup_cache (
          query TEXT PRIMARY KEY, payload TEXT NOT NULL,
          fetched INTEGER NOT NULL, expires INTEGER NOT NULL)''');
      },
    );
  }

  @override
  Future<List<TitleEntry>> recent() async {
    final db = await database();
    final rows = await db.query(
      'lookup_cache',
      columns: ['payload'],
      where: "expires > ? AND query NOT LIKE 'ai-guide/%'",
      whereArgs: [DateTime.now().millisecondsSinceEpoch],
      orderBy: 'fetched DESC',
      limit: 24,
    );
    final titles = <TitleEntry>{};
    for (final row in rows) {
      try {
        titles.add(
          TitleEntry.fromGuide(
            Guide.parse(jsonDecode(row['payload'] as String)),
          ),
        );
      } on FormatException {
        continue;
      }
    }
    return titles.toList();
  }

  @override
  Future<Shelf> load() async {
    final db = await database();
    final rows = await db.query('shelf', orderBy: 'seq');
    final result = <TitleEntry, String>{};
    for (final row in rows) {
      final snapshot = row['snapshot'] as String?;
      final item = snapshot == null
          ? catalog.firstWhere((entry) => entry.id == row['id'])
          : TitleEntry.fromGuide(Guide.parse(jsonDecode(snapshot)));
      result[item] = row['state']! as String;
    }
    return result;
  }

  @override
  Future<void> put(TitleEntry item, String? state) async {
    final db = await database();
    if (state == null) {
      await db.delete('shelf', where: 'id = ?', whereArgs: [item.id]);
    } else {
      await db.insert('shelf', {
        'id': item.id,
        'state': state,
        'snapshot': item.guide?.payload,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  @override
  Future<Lookup?> cached(String query, {bool stale = false}) async {
    final db = await database();
    final rows = await db.query(
      'lookup_cache',
      where: 'query = ?',
      whereArgs: [normalize(query)],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.first;
    if (!stale &&
        (row['expires'] as int) <= DateTime.now().millisecondsSinceEpoch) {
      return null;
    }
    try {
      return Lookup(
        Guide.parse(jsonDecode(row['payload'] as String)),
        savedAt: DateTime.fromMillisecondsSinceEpoch(row['fetched'] as int),
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> cache(String query, Guide guide) async {
    final db = await database();
    final now = DateTime.now().toUtc();
    await db.transaction((txn) async {
      await txn.insert('lookup_cache', {
        'query': normalize(query),
        'payload': guide.payload,
        'fetched': now.millisecondsSinceEpoch,
        'expires': expiresAt(
          now,
          changing: guide.changing,
        ).millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete(
        'lookup_cache',
        where: 'expires <= ?',
        whereArgs: [now.millisecondsSinceEpoch],
      );
      if (!query.startsWith('ai-guide/')) {
        await txn.update(
          'shelf',
          {'snapshot': guide.payload},
          where: 'id = ?',
          whereArgs: [guide.id],
        );
      }
    });
  }

  @override
  Future<void> clearCache() async {
    final db = await database();
    await db.delete('lookup_cache');
  }
}
