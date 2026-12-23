import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

import '../models/guide.dart';

typedef TmdbRow = Map<String, Object?>;

String tmdbName(String s) => normalize(s).replaceAll('’', "'");

TmdbRow? matchTmdb(List<dynamic> results, String title, String year, bool tv) {
  final hits = results.whereType<TmdbRow>().where((r) {
    final date = r[tv ? 'first_air_date' : 'release_date'];
    final field = tv ? 'name' : 'title';
    return r['id'] is int &&
        r['adult'] != true &&
        date is String &&
        date.startsWith('$year-') &&
        [
          r[field],
          r['original_$field'],
        ].any((v) => v is String && tmdbName(v) == tmdbName(title));
  }).toList();
  return hits.length == 1 ? hits.single : null;
}

class TmdbProblem implements Exception {
  final String message;
  const TmdbProblem(this.message);
}

class Tmdb {
  static final _vault = FlutterSecureStorage();
  static const _key = 'reelbeli.tmdb.read.v1';
  static Future<String?> token() => _vault.read(key: _key);
  static Future<void> remove() => _vault.delete(key: _key);
  static int _generation = 0;
  static Future<Database> _open() => openDatabase(
    'reelbeli_posters.db',
    version: 1,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE cards (keyid TEXT PRIMARY KEY, saved INTEGER, tmdb INTEGER, imdb TEXT, score REAL, votes INTEGER, poster BLOB)',
      );
    },
  );
  static Future<void> clear() async {
    _generation++;
    final db = await _open();
    await db.delete('cards');
    await db.execute(
      'CREATE TABLE IF NOT EXISTS browse (query TEXT PRIMARY KEY, saved INTEGER, payload TEXT)',
    );
    await db.delete('browse');
  }

  static Future<TmdbRow?> read(Guide g) async {
    final rows = await (await _open()).query(
      'cards',
      where: 'keyid=?',
      whereArgs: [g.id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Future<Uint8List> _get(Uri uri, {String? bearer}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    Future<Uint8List> run() async {
      final req = await client.getUrl(uri);
      req.followRedirects = false;
      if (bearer != null) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
      }
      final res = await req.close();
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const TmdbProblem(
          'Access denied. Check your TMDB Read Access Token.',
        );
      }
      if (res.statusCode == 429) {
        throw const TmdbProblem('TMDB rate limit reached. Try later.');
      }
      if (res.statusCode != 200) {
        throw TmdbProblem('TMDB HTTP ${res.statusCode}. Try later.');
      }
      if (bearer == null && res.headers.contentType?.primaryType != 'image') {
        throw const FormatException();
      }
      final bytes = BytesBuilder(copy: false);
      await for (final part in res) {
        if (bytes.length + part.length > 900000) {
          throw const FormatException();
        }
        bytes.add(part);
      }
      return bytes.takeBytes();
    }

    try {
      return await run().timeout(const Duration(seconds: 12));
    } finally {
      client.close(force: true);
    }
  }

  static Future<TmdbRow> _api(
    String path,
    String token, [
    Map<String, String>? params,
  ]) async {
    final bytes = await _get(
      Uri.https('api.themoviedb.org', '/3/$path', params),
      bearer: token,
    );
    return jsonDecode(utf8.decode(bytes)) as TmdbRow;
  }

  static Future<void> verify(String input) async {
    final value = input.trim();
    if (value.isEmpty || RegExp(r'\s').hasMatch(value)) {
      throw const TmdbProblem(
        'Paste only the Read Access Token, without Bearer.',
      );
    }
    final auth = await _api('authentication', value);
    if (auth['success'] != true) {
      throw const TmdbProblem('Token validation failed.');
    }
    await _vault.write(key: _key, value: value);
  }

  static Future<String> _credential() async {
    final key = await token();
    if (key == null) {
      throw const TmdbProblem('Connect TMDB in Settings first.');
    }
    return key;
  }

  static Future<TmdbRow> details(String kind, int id) async => _api(
    '$kind/$id',
    await _credential(),
    {'append_to_response': 'credits,external_ids'},
  );
  static Future<TmdbRow> collection(int id) async =>
      _api('collection/$id', await _credential());

  static Future<TmdbRow> listing(
    String path,
    Map<String, String> params, {
    bool refresh = false,
  }) async {
    final db = await _open();
    final epoch = _generation;
    await db.execute(
      'CREATE TABLE IF NOT EXISTS browse (query TEXT PRIMARY KEY, saved INTEGER, payload TEXT)',
    );
    final signature = Map<String, String>.of(params)
      ..remove('primary_release_date.lte');
    if (signature.containsKey('query')) {
      signature['query'] = normalize(signature['query']!);
    }
    final key = jsonEncode([path, signature]);
    final rows = await db.query('browse', where: 'query=?', whereArgs: [key]);
    final now = DateTime.now().millisecondsSinceEpoch;
    TmdbRow? old;
    if (rows.isNotEmpty) {
      old = jsonDecode(rows.first['payload'] as String) as TmdbRow;
      if (!refresh &&
          now - (rows.first['saved'] as int) <
              const Duration(days: 1).inMilliseconds) {
        return old;
      }
    }
    try {
      final response = await _api(path, await _credential(), params);
      if (response['results'] is! List) {
        throw const FormatException();
      }
      await db.transaction((tx) async {
        if (epoch != _generation) {
          return;
        }
        await tx.insert('browse', {
          'query': key,
          'saved': now,
          'payload': jsonEncode(response),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await tx.execute(
          'DELETE FROM browse WHERE query NOT IN (SELECT query FROM browse ORDER BY saved DESC LIMIT 60)',
        );
      });
      return response;
    } catch (_) {
      if (old != null && !refresh) {
        return old;
      }
      rethrow;
    }
  }

  static Future<TmdbRow> storeCard(Guide g, TmdbRow data) async {
    final ext = data['external_ids'];
    final imdb = ext is TmdbRow ? ext['imdb_id'] : data['imdb_id'];
    return _save(
      g,
      data,
      data['id'] as int,
      imdb is String ? imdb : null,
      _generation,
    );
  }

  static Future<TmdbRow> fetch(Guide g, String credential) async {
    final epoch = _generation;
    final tv = g.type == 'Series';
    final kind = tv ? 'tv' : 'movie';
    if (g.tmdbId != null) {
      final known = await _api('$kind/${g.tmdbId}', credential, {
        'append_to_response': 'external_ids',
      });
      if (known['id'] != g.tmdbId) {
        throw const TmdbProblem('TMDB ID mismatch.');
      }
      return storeCard(g, known);
    }
    final data = await _api('search/$kind', credential, {
      'query': g.title,
      'include_adult': 'false',
      (tv ? 'first_air_date_year' : 'primary_release_year'): g.year,
    });
    final hit = matchTmdb(data['results'] as List, g.title, g.year, tv);
    if (hit == null || data['total_pages'] != 1) {
      throw const TmdbProblem('No unique TMDB match for this title and year.');
    }
    final id = hit['id'] as int;
    String? imdb;
    try {
      final ext = await _api('$kind/$id/external_ids', credential);
      final value = ext['imdb_id'];
      if (value is String && RegExp(r'^tt[0-9]+$').hasMatch(value)) {
        imdb = value;
      }
    } catch (_) {
      /* Optional ID. */
    }
    return _save(g, hit, id, imdb, epoch);
  }

  static Future<TmdbRow> _save(
    Guide g,
    TmdbRow hit,
    int id,
    String? imdb,
    int epoch,
  ) async {
    Uint8List? poster;
    final path = hit['poster_path'];
    if (path is String &&
        RegExp(r'^/[A-Za-z0-9_-]+\.(jpg|png|webp)$').hasMatch(path)) {
      try {
        poster = await _get(Uri.https('image.tmdb.org', '/t/p/w342$path'));
      } catch (_) {
        /* Keep the rating if the image host is unavailable. */
      }
    }
    final db = await _open();
    final previous = await read(g);
    final same = previous?['tmdb'] == id;
    final row = <String, Object?>{
      'keyid': g.id,
      'saved': DateTime.now().millisecondsSinceEpoch,
      'tmdb': id,
      'imdb': imdb ?? (same ? (previous?['imdb']) : null),
      'score': (hit['vote_average'] as num?)?.toDouble(),
      'votes': hit['vote_count'] as int? ?? 0,
      'poster': poster ?? (same ? (previous?['poster']) : null),
    };
    await db.transaction((tx) async {
      if (epoch != _generation) {
        throw const TmdbProblem('Cache cleared.');
      }
      await tx.insert(
        'cards',
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await tx.execute(
        "DELETE FROM cards WHERE keyid NOT LIKE 'related:%' AND keyid NOT IN (SELECT keyid FROM cards WHERE keyid NOT LIKE 'related:%' ORDER BY saved DESC LIMIT 150)",
      );
    });
    return row;
  }

  static String _relatedKey(String line) => 'related:${normalize(line)}';

  static Future<Map<String, Uint8List>> cachedPosters(Set<String> lines) async {
    if (lines.isEmpty) {
      return {};
    }
    final keys = {for (final line in lines) _relatedKey(line): line};
    final db = await _open();
    final slots = List.filled(keys.length, '?').join(',');
    final rows = await db.query(
      'cards',
      columns: ['keyid', 'poster'],
      where: 'keyid IN ($slots)',
      whereArgs: keys.keys.toList(),
    );
    return {
      for (final row in rows)
        if (row['poster'] is Uint8List)
          (keys[row['keyid']]!): row['poster'] as Uint8List,
    };
  }

  static Future<Uint8List?> related(String line, {bool online = false}) async {
    final epoch = _generation;
    final parts = relatedParts(line);
    if (parts == null) {
      return null;
    }
    final db = await _open();
    final key = _relatedKey(line);
    final cached = await db.query(
      'cards',
      columns: ['poster'],
      where: 'keyid=?',
      whereArgs: [key],
    );
    if (cached.isNotEmpty) {
      return cached.first['poster'] as Uint8List?;
    }
    if (!online) {
      return null;
    }
    final credential = await token();
    if (credential == null) {
      throw const TmdbProblem('Connect TMDB in Settings first.');
    }
    final data = await _api('search/multi', credential, {
      'query': parts.$1,
      'include_adult': 'false',
    });
    final hit = matchRelated(data, parts.$1, parts.$2);
    final path = hit?['poster_path'];
    if (path is! String ||
        !RegExp(r'^/[A-Za-z0-9_-]+\.(jpg|png|webp)$').hasMatch(path)) {
      throw const TmdbProblem(
        'No clear poster match. Tap the title to search.',
      );
    }
    final bytes = await _get(Uri.https('image.tmdb.org', '/t/p/w154$path'));
    await db.transaction((tx) async {
      if (epoch != _generation) {
        throw const TmdbProblem('Cache cleared.');
      }
      await tx.insert('cards', {
        'keyid': key,
        'saved': DateTime.now().millisecondsSinceEpoch,
        'poster': bytes,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await tx.execute(
        "DELETE FROM cards WHERE keyid LIKE 'related:%' AND keyid NOT IN (SELECT keyid FROM cards WHERE keyid LIKE 'related:%' ORDER BY saved DESC LIMIT 120)",
      );
    });
    return bytes;
  }
}

(String, String)? relatedParts(String line) {
  final m = RegExp(r'^(.{1,152}) \(([12][0-9]{3})\)$').firstMatch(line.trim());
  return m == null ? null : (m[1]!, m[2]!);
}

TmdbRow? matchRelated(TmdbRow response, String title, String year) {
  final list = response['results'];
  if (response['total_pages'] != 1 || list is! List) {
    return null;
  }
  final matches = <TmdbRow>[];
  for (final entry in list.whereType<TmdbRow>()) {
    final type = entry['media_type'];
    if (type != 'movie' && type != 'tv') {
      continue;
    }
    if (matchTmdb([entry], title, year, type == 'tv') != null) {
      matches.add(entry);
    }
  }
  return matches.length == 1 ? matches.single : null;
}
