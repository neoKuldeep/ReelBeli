import 'guide.dart';

// Fictional sample data. No API keys, network calls or external assets.
class TitleEntry {
  final String title, type, genre, length, reason;
  final int color;
  final Guide? guide;
  String get id => guide?.id ?? 'demo:$title';
  factory TitleEntry.fromGuide(Guide g) => TitleEntry(
    g.title,
    g.type,
    g.info['genre']!,
    g.info['length']!,
    g.info['why']!,
    g.type == 'Movie' ? 0xff9e373c : 0xff295fa7,
    guide: g,
  );
  @override
  bool operator ==(Object other) => other is TitleEntry && other.id == id;
  @override
  int get hashCode => id.hashCode;
  const TitleEntry(
    this.title,
    this.type,
    this.genre,
    this.length,
    this.reason,
    this.color, {
    this.guide,
  });
}

const catalog = [
  TitleEntry(
    'Last Light',
    'Movie',
    'Mystery',
    '1h 42m',
    'A lighthouse goes dark every night at 11:04. Pick this if you enjoy quiet mysteries with clues you can piece together.',
    0xffc74438,
  ),
  TitleEntry(
    'Blue Orbit',
    'Series',
    'Sci-fi',
    '6 episodes',
    'A radio operator hears tomorrow’s news from a forgotten satellite. Each episode follows one impossible decision.',
    0xff295fa7,
  ),
  TitleEntry(
    'Paper Boats',
    'Movie',
    'Drama',
    '1h 28m',
    'Two siblings return to their riverside home before the monsoon. A gentle choice for a slower evening.',
    0xff14796e,
  ),
  TitleEntry(
    'Night Shift',
    'Movie',
    'Thriller',
    '1h 36m',
    'A taxi driver has one night to find a passenger who vanished mid-ride. Pick this for a fast chase through empty streets.',
    0xff73479c,
  ),
  TitleEntry(
    'Sunday Club',
    'Series',
    'Comedy',
    '8 episodes',
    'Five neighbours try to save their tiny cinema. Short episodes and low stakes make this an easy watch.',
    0xffaf622a,
  ),
  TitleEntry(
    'Echo Ridge',
    'Series',
    'Mystery',
    '5 episodes',
    'A mountain rescue team gets calls from its own abandoned camp. Follow a trail of false leads across five nights.',
    0xff3f546e,
  ),
];
