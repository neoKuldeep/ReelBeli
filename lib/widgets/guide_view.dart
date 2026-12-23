import 'dart:typed_data';

import '../services/tmdb.dart';

import 'package:material_ui/material_ui.dart';

import '../models/guide.dart';

class GuideView extends StatefulWidget {
  final Guide guide;
  final void Function(String) onSearch;
  const GuideView(this.guide, {required this.onSearch, super.key});
  @override
  State<GuideView> createState() => _GuideViewState();
}

class _GuideViewState extends State<GuideView> {
  static const modes = {
    'watch': 'Suggested',
    'release': 'Release',
    'story': 'Story',
  };
  static const pink = Color(0xffffa5ab);
  String selected = 'watch';
  bool wider = false;
  final posters = <String, Uint8List>{};
  String? pending;
  @override
  void initState() {
    super.initState();
    loadCached();
  }

  Future<void> loadCached() async {
    final lines = widget.guide.groups.entries
        .where((e) => e.key != 'cast')
        .expand((e) => e.value)
        .toSet();
    try {
      final found = await Tmdb.cachedPosters(lines);
      if (mounted && found.isNotEmpty) {
        setState(() => posters.addAll(found));
      }
    } catch (_) {
      /* Reading a guide does not depend on poster storage. */
    }
  }

  Future<void> requestPoster(String line) async {
    if (pending != null) {
      return;
    }
    setState(() => pending = line);
    try {
      final bytes = await Tmdb.related(line, online: true);
      if (mounted && bytes != null) {
        setState(() => posters[line] = bytes);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is TmdbProblem
                  ? e.message
                  : 'Poster unavailable. Try again later.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => pending = null);
      }
    }
  }

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
    ),
  );

  Widget entry(String line, {int? position}) {
    final guide = widget.guide;
    final current =
        normalize(line) == normalize('${guide.title} (${guide.year})');
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: current ? const Color(0xff482128) : const Color(0xff18181c),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: current ? null : () => widget.onSearch(line),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            child: Row(
              children: [
                if (position != null)
                  SizedBox(
                    width: 32,
                    child: Text(
                      position.toString().padLeft(2, '0'),
                      style: const TextStyle(
                        color: pink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (!current && relatedParts(line) != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: posters.containsKey(line)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.memory(
                              posters[line]!,
                              width: 36,
                              height: 54,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : pending == line
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            tooltip: 'Load poster from TMDB',
                            onPressed: pending == null
                                ? () => requestPoster(line)
                                : null,
                            icon: const Icon(
                              Icons.image_outlined,
                              size: 22,
                              color: pink,
                            ),
                          ),
                  ),
                Expanded(
                  child: Text(
                    line,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: current ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (current)
                  const Text('Here', style: TextStyle(color: pink))
                else
                  const Icon(Icons.search, size: 19, color: pink),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.guide.info;
    final groups = widget.guide.groups;
    const universe = {
      'watch': 'universeWatch',
      'release': 'universeRelease',
      'story': 'universeStory',
    };
    final hasWide = universe.values.any((k) => groups[k]!.isNotEmpty);
    final hasCore = modes.keys.any((k) => groups[k]!.isNotEmpty);
    final showWide = hasWide && (wider || !hasCore);
    List<String> order(String mode) =>
        groups[showWide ? universe[mode]! : mode]!;
    final available = modes.keys.where((k) => order(k).isNotEmpty).toList();
    final active = available.contains(selected)
        ? selected
        : available.firstOrNull;
    final credits = [
      info['language']!,
      info['creator']!,
    ].where((v) => v.isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        const Text(
          'Gemini guide · Details and viewing orders may be inaccurate.',
          style: TextStyle(color: pink, fontSize: 12),
        ),
        if (groups.entries.any((e) => e.key != 'cast' && e.value.isNotEmpty))
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Tap an image icon to look up a poster on TMDB. Tap a title to prepare a search.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
        if (active != null) ...[
          heading(showWide ? 'Wider universe' : 'Watch order'),
          if (hasCore && hasWide)
            Wrap(
              spacing: 8,
              children: [
                for (final wide in [false, true])
                  ChoiceChip(
                    label: Text(wide ? 'Universe' : 'Franchise'),
                    selected: wide == showWide,
                    onSelected: (_) => setState(() => wider = wide),
                  ),
              ],
            ),
          if (showWide)
            const Text(
              'Selected connected titles. Large universes may be incomplete.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final mode in available)
                ChoiceChip(
                  key: Key('order-$mode'),
                  label: Text(modes[mode]!),
                  selected: mode == active,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => selected = mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (index, line) in order(active).indexed)
            entry(line, position: index + 1),
        ],
        heading('Overview'),
        Text(info['summary']!, style: const TextStyle(height: 1.5)),
        if (credits.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(credits, style: const TextStyle(color: Colors.white70)),
          ),
        if (info['why']!.isNotEmpty) ...[
          heading('Why watch?'),
          Text(info['why']!, style: const TextStyle(height: 1.5)),
        ],
        if (groups['cast']!.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Cast (${groups["cast"]!.length})'),
            children: [
              for (final actor in groups['cast']!)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(actor),
                  ),
                ),
            ],
          ),
        for (final k in [
          'previous',
          'prequels',
          'sequels',
          'spinoffs',
          'similar',
        ])
          if (groups[k]!.isNotEmpty) ...[
            heading(
              k == 'prequels' && groups['previous']!.isEmpty
                  ? 'Earlier entries & prequels'
                  : sections[k]!,
            ),
            for (final line in groups[k]!) entry(line),
          ],
      ],
    );
  }
}
