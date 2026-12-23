import 'dart:convert';

String normalize(String input) =>
    input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

// Month-end dates clamp to the last day of the target month in UTC.
DateTime expiresAt(DateTime time, {required bool changing}) {
  final d = time.toUtc();
  if (changing) {
    return d.add(const Duration(days: 7));
  }
  final last = DateTime.utc(d.year, d.month + 7, 0).day;
  return DateTime.utc(
    d.year,
    d.month + 6,
    d.day > last ? last : d.day,
    d.hour,
    d.minute,
    d.second,
    d.millisecond,
    d.microsecond,
  );
}

const facts = [
  'title',
  'year',
  'type',
  'genre',
  'length',
  'language',
  'creator',
  'summary',
  'why',
  'status',
];
const extraSections = {
  'previous': 'Earlier installments',
  'universeRelease': 'Universe release order',
  'universeStory': 'Universe story order',
  'universeWatch': 'Universe essentials',
};
const sections = {
  ...extraSections,
  'cast': 'Cast',
  'prequels': 'Prequels',
  'sequels': 'Sequels',
  'spinoffs': 'Spin-offs',
  'release': 'Release order',
  'story': 'Story order',
  'watch': 'Suggested watch order',
  'similar': 'Similar picks',
};
const statuses = ['released', 'ongoing', 'upcoming', 'unknown'];

class Guide {
  final Map<String, String> info;
  final Map<String, List<String>> groups;
  final int? tmdbId;
  Guide._(this.info, this.groups, this.tmdbId);
  String get title => info['title']!;
  String get type => info['type']!;
  String get year => info['year']!;
  bool get changing => info['status'] != 'released';
  String get id => tmdbId != null
      ? 'tmdb/$type/$tmdbId'
      : jsonEncode([
          'ai',
          normalize(title),
          year,
          type,
          normalize(info['language']!),
        ]);
  String get payload =>
      jsonEncode({...info, ...groups, if (tmdbId != null) 'tmdbId': tmdbId});

  factory Guide.parse(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing guide');
    }
    final info = <String, String>{};
    for (final key in facts) {
      final value = data[key];
      if (value is! String || value.length > 1800) {
        throw FormatException(key);
      }
      info[key] = value.trim();
    }
    if (info['title']!.isEmpty ||
        info['title']!.length > 220 ||
        !RegExp(r'^[12][0-9]{3}$').hasMatch(info['year']!) ||
        !['Movie', 'Series'].contains(info['type']) ||
        !statuses.contains(info['status']) ||
        info['summary']!.isEmpty) {
      throw const FormatException('Invalid title');
    }
    final groups = <String, List<String>>{};
    for (final key in sections.keys) {
      if (!data.containsKey(key) && extraSections.containsKey(key)) {
        groups[key] = <String>[];
        continue;
      }
      final value = data[key];
      if (value is! List ||
          value.length > 60 ||
          value.any((v) => v is! String || v.length > 320)) {
        throw FormatException(key);
      }
      groups[key] = value
          .cast<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
    }
    final external = data['tmdbId'];
    return Guide._(
      info,
      groups,
      external is int && external > 0 ? external : null,
    );
  }
}

class Lookup {
  final Guide? guide;
  final List<String> options;
  final DateTime? savedAt;
  Lookup(this.guide, {this.options = const [], this.savedAt});
  factory Lookup.parse(String text) {
    final json = jsonDecode(text);
    if (json is! Map<String, dynamic>) {
      throw const FormatException();
    }
    final matches = json['matches'];
    if (matches is! List || matches.length > 1) {
      throw const FormatException();
    }
    if (matches.isNotEmpty) {
      return Lookup(Guide.parse(matches.single));
    }
    final other = json['options'];
    if (other is! List ||
        other.length > 6 ||
        other.any((v) => v is! String || v.length > 140)) {
      throw const FormatException();
    }
    return Lookup(null, options: other.cast<String>());
  }
}
