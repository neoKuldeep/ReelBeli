import '../database/library.dart';
import '../models/guide.dart';
import '../models/title_entry.dart';
import 'tmdb.dart';

const genreNames = <int, String>{
  28: 'Action',
  12: 'Adventure',
  16: 'Animation',
  35: 'Comedy',
  80: 'Crime',
  99: 'Documentary',
  18: 'Drama',
  10751: 'Family',
  14: 'Fantasy',
  36: 'History',
  27: 'Horror',
  10402: 'Music',
  9648: 'Mystery',
  10749: 'Romance',
  878: 'Science Fiction',
  10770: 'TV Movie',
  53: 'Thriller',
  10752: 'War',
  37: 'Western',
};
const moods = <String, List<int>>{
  'Feel good': [35, 10751, 10402],
  'Thrilling': [53, 80, 9648],
  'Romantic': [10749],
  'Adventurous': [28, 12],
  'Other worlds': [878, 14],
  'Scary': [27],
  'Thoughtful': [18, 99],
};

List<TmdbRow> rows(Object? value) =>
    value is List ? value.whereType<TmdbRow>().toList() : [];
String textOf(Object? value) => value is String ? value.trim() : '';
String yearOf(Object? value) =>
    RegExp(r'^[12]\d{3}').firstMatch(textOf(value))?.group(0) ?? '';

class Hit {
  final int id;
  final bool tv;
  final String name, year;
  final List<int> genres;
  final double score;
  const Hit(this.id, this.tv, this.name, this.year, this.genres, this.score);
  String get kind => tv ? 'tv' : 'movie';
  String get type => tv ? 'Series' : 'Movie';
  String get key => 'tmdb/$kind/$id';
  String get label => '$name ($year)';
  static Hit? parse(TmdbRow data, {bool movie = false}) {
    final kind = movie ? 'movie' : data['media_type'];
    if (kind != 'movie' && kind != 'tv') {
      return null;
    }
    final tv = kind == 'tv';
    final id = data['id'];
    final title = textOf(data[tv ? 'name' : 'title']);
    final year = yearOf(data[tv ? 'first_air_date' : 'release_date']);
    if (data['adult'] == true ||
        id is! int ||
        id <= 0 ||
        year.isEmpty ||
        title.isEmpty ||
        title.length > 220) {
      return null;
    }
    final ids = data['genre_ids'];
    return Hit(
      id,
      tv,
      title,
      year,
      ids is List ? ids.whereType<int>().toList() : <int>[],
      (data['vote_average'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

List<Hit> parseHits(TmdbRow data, {bool movies = false, String? year}) {
  final unique = <String, Hit>{};
  for (final row in rows(data['results'])) {
    final hit = Hit.parse(row, movie: movies);
    if (hit != null && (year == null || hit.year == year)) {
      unique[hit.key] = hit;
    }
  }
  return unique.values.toList();
}

String canonical(String s) =>
    normalize(s).replaceAll(RegExp(r"[^a-z0-9\u0080-\uffff]"), '');
bool sameWork(Guide g, Hit h) {
  if (g.type != h.type) {
    return false;
  }
  if (g.tmdbId != null) {
    return g.tmdbId == h.id;
  }
  return g.year == h.year && canonical(g.title) == canonical(h.name);
}

bool matchesGuide(Guide expected, Guide answer) =>
    expected.year == answer.year &&
    expected.type == answer.type &&
    canonical(expected.title) == canonical(answer.title);

Set<int> genreIds(String genre) {
  final names = genre
      .toLowerCase()
      .replaceAll('sci-fi', 'science fiction')
      .replaceAll('sci fi', 'science fiction')
      .split(RegExp(r'[,/&|·]+'))
      .map((s) => s.trim())
      .toSet();
  return {
    for (final e in genreNames.entries)
      if (names.contains(e.value.toLowerCase())) e.key,
  };
}

class Pick {
  final Hit hit;
  final String why;
  final double rank;
  const Pick(this.hit, this.why, this.rank);
}

List<Pick> rankPicks(
  List<Hit> candidates,
  Iterable<TitleEntry> history,
  String mood,
) {
  final seen = history
      .map((e) => e.guide)
      .whereType<Guide>()
      .toList()
      .reversed
      .toList();
  final profile = <int, double>{};
  final example = <int, String>{};
  for (final (index, g) in seen.take(60).indexed) {
    for (final id in genreIds(g.info['genre']!)) {
      profile[id] = (profile[id] ?? 0.0) + 1 / (1 + index / 12);
      example.putIfAbsent(id, () => g.title);
    }
  }
  final result = <Pick>[];
  for (final h in candidates) {
    if (h.tv ||
        seen.any((g) => sameWork(g, h)) ||
        !h.genres.any(moods[mood]!.contains)) {
      continue;
    }
    final shared = h.genres.where(profile.containsKey).toList()
      ..sort((a, b) => profile[b]!.compareTo(profile[a]!));
    final affinity = shared
        .take(3)
        .fold<double>(0, (total, id) => total + profile[id]!);
    final why = shared.isEmpty
        ? '$mood · Popular in this mood'
        : '$mood · ${genreNames[shared.first]} like ${example[shared.first]}';
    result.add(Pick(h, why, affinity + h.score / 20));
  }
  result.sort((a, b) => b.rank.compareTo(a.rank));
  return result.take(8).toList();
}

List<String> collectionOrder(List<TmdbRow> parts) {
  final valid =
      parts
          .where(
            (p) =>
                Hit.parse(p, movie: true) != null &&
                RegExp(r'^\d{4}-\d\d-\d\d$')
                    .hasMatch(textOf(p['release_date'])),
          )
          .toList()
        ..sort(
          (a, b) =>
              textOf(a['release_date']).compareTo(textOf(b['release_date'])),
        );
  return valid
      .map((r) => Hit.parse(r, movie: true)!.label)
      .toSet()
      .take(60)
      .toList();
}

Guide fromDetails(Hit h, TmdbRow d, List<TmdbRow> parts) {
  if (d['id'] != h.id || d['adult'] == true) {
    throw const TmdbProblem('Title mismatch. Search again.');
  }
  final credits = d['credits'];
  final cast = credits is TmdbRow ? rows(credits['cast']) : <TmdbRow>[];
  final crew = credits is TmdbRow ? rows(credits['crew']) : <TmdbRow>[];
  String names(Iterable<TmdbRow> people) => people
      .map((r) => textOf(r['name']))
      .where((v) => v.isNotEmpty)
      .take(8)
      .join(', ');
  final duration = d[h.tv ? 'number_of_seasons' : 'runtime'];
  final status = textOf(d['status']);
  final summary = textOf(d['overview']);
  final order = collectionOrder(parts);
  final language = textOf(d['original_language']);
  return Guide.parse(<String, dynamic>{
    for (final k in sections.keys) k: <String>[],
    'tmdbId': h.id,
    'title': h.name,
    'year': h.year,
    'type': h.type,
    'genre': names(rows(d['genres'])),
    'language': language.toUpperCase(),
    'creator': names(
      h.tv ? rows(d['created_by']) : crew.where((r) => r['job'] == 'Director'),
    ),
    'length': duration is int && duration > 0
        ? (h.tv ? '$duration seasons' : '$duration min')
        : '',
    'status': ['Released', 'Ended', 'Canceled'].contains(status)
        ? 'released'
        : (h.tv && status == 'Returning Series' ? 'ongoing' : 'unknown'),
    'summary': summary.isEmpty
        ? 'No overview available.'
        : summary.substring(0, summary.length.clamp(0, 1800).toInt()),
    'why': '',
    'cast': cast.map((p) => textOf(p['name'])).take(10).toList(),
    'release': order,
  });
}

class Catalog {
  static Future<List<Hit>> search(String query, {bool refresh = false}) async {
    final parts = relatedParts(query);
    final data = await Tmdb.listing('search/multi', {
      'query': parts?.$1 ?? query,
      'include_adult': 'false',
    }, refresh: refresh);
    return parseHits(data, year: parts?.$2);
  }

  static Future<List<Hit>> suggestions(
    String mood, {
    bool refresh = false,
  }) async {
    final data = await Tmdb.listing('discover/movie', {
      'with_genres': moods[mood]!.join('|'),
      'include_adult': 'false',
      'sort_by': 'popularity.desc',
      'vote_count.gte': '75',
      'primary_release_date.lte': DateTime.now()
          .toUtc()
          .toIso8601String()
          .split('T')
          .first,
    }, refresh: refresh);
    return parseHits(data, movies: true);
  }

  static Future<Guide> open(Hit h, Library library) async {
    final cached = await library.cached(h.key);
    if (cached?.guide != null) {
      return cached!.guide!;
    }
    try {
      final data = await Tmdb.details(h.kind, h.id);
      final collection = data['belongs_to_collection'];
      List<TmdbRow> parts = [];
      if (!h.tv && collection is TmdbRow && collection['id'] is int) {
        try {
          parts = rows(
            (await Tmdb.collection(collection['id'] as int))['parts'],
          );
        } catch (_) {
          /* The movie can still open. */
        }
      }
      final g = fromDetails(h, data, parts);
      await library.cache(h.key, g);
      try {
        await Tmdb.storeCard(g, data);
      } catch (_) {
        /* Images are optional. */
      }
      return g;
    } catch (_) {
      final old = await library.cached(h.key, stale: true);
      if (old?.guide != null) {
        return old!.guide!;
      }
      rethrow;
    }
  }
}
