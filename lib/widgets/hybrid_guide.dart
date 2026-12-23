import 'package:material_ui/material_ui.dart';

import '../database/library.dart';
import '../services/gemini.dart';
import '../services/catalog.dart';
import '../models/guide.dart';
import 'guide_view.dart';

class HybridGuide extends StatefulWidget {
  final Guide guide;
  final Library library;
  final Credentials credentials;
  final void Function(String) onSearch;
  const HybridGuide(
    this.guide,
    this.library,
    this.credentials,
    this.onSearch, {
    super.key,
  });
  @override
  State<HybridGuide> createState() => _HybridGuideState();
}

class _HybridGuideState extends State<HybridGuide> {
  Guide? ai;
  bool busy = true;
  String note = '';
  Guide get base => widget.guide;
  String get label => '${base.title} (${base.year})';
  String get keyName => 'ai-guide/${base.id}';

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      for (final query in [keyName, label, base.title]) {
        final result = await widget.library.cached(query);
        final candidate = result?.guide;
        if (candidate != null &&
            candidate.tmdbId == null &&
            matchesGuide(base, candidate)) {
          ai = candidate;
          note = 'Saved AI guide';
          break;
        }
      }
    } catch (_) {
      note = 'Could not read the AI cache.';
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  Future<void> generate() async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final token = await widget.credentials.read();
      if (token == null) {
        throw const SearchFailure(
          'Add a Gemini key in Settings to generate a guide.',
        );
      }
      await widget.credentials.loadModel();
      final reply = await fetchGuide(
        '$label ${base.type}',
        token,
        widget.credentials.model,
        collection: base.groups['release']!,
      );
      final answer = reply.guide;
      if (answer == null || !matchesGuide(base, answer)) {
        throw const SearchFailure(
          'Gemini could not confirm the same title, year and type. Kept TMDB details.',
        );
      }
      ai = answer;
      await widget.library.cache(keyName, answer);
      note = 'AI guide saved on this phone.';
    } on SearchFailure catch (e) {
      note = '${e.message} TMDB details are still available.';
    } catch (_) {
      note = 'Could not save the guide. Check storage.';
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final parts = base.groups['release']!;
    final info = base.info;
    final cast = base.groups['cast']!;
    final position = parts.indexWhere((v) => normalize(v) == normalize(label));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 28),
        Text(
          'Story connections',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        const Text(
          'Optional Gemini guide for prequels, sequels, spin-offs and viewing orders. Sends this title, year, type and available collection names to Google.',
        ),
        if (busy)
          const LinearProgressIndicator()
        else
          FilledButton.tonalIcon(
            key: const Key('generate-ai'),
            onPressed: generate,
            icon: const Icon(Icons.auto_awesome),
            label: Text(ai == null ? 'Generate AI Guide' : 'Refresh AI Guide'),
          ),
        if (note.isNotEmpty)
          Text(note, style: const TextStyle(color: Color(0xffffb5ba))),
        if (ai != null)
          ExpansionTile(
            key: ValueKey(ai),
            initiallyExpanded: true,
            tilePadding: EdgeInsets.zero,
            title: const Text('AI guide'),
            children: [GuideView(ai!, onSearch: widget.onSearch)],
          ),
        if (parts.length > 1) ...[
          const SizedBox(height: 18),
          Text(
            'TMDB collection',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Ordered by release date. Related stories may take place in a different order.',
          ),
          for (final (i, name) in parts.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Text('${i + 1}'),
              title: Text(name),
              subtitle: position < 0
                  ? null
                  : Text(
                      i == position
                          ? 'Selected'
                          : i < position
                          ? 'Earlier release'
                          : 'Later release',
                    ),
              selected: position == i,
              trailing: position == i ? null : const Icon(Icons.search),
              onTap: position == i ? null : () => widget.onSearch(name),
            ),
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              base.type == 'Series'
                  ? 'Series connections are in the optional guide.'
                  : 'No collection loaded. This title may still have related films.',
            ),
          ),
        Text('Overview · TMDB', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(info['summary']!, style: const TextStyle(height: 1.5)),
        if (info['creator']!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(info['creator']!),
          ),
        if (cast.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Cast (${cast.length})'),
            children: [for (final actor in cast) ListTile(title: Text(actor))],
          ),
      ],
    );
  }
}
