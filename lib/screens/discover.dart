import '../models/guide.dart';
import '../widgets/result_card.dart';
import '../services/catalog.dart';
import '../services/tmdb.dart';
import '../widgets/hybrid_guide.dart';
import 'mood.dart';
import '../widgets/tmdb_panel.dart';

import 'package:material_ui/material_ui.dart';

import '../models/title_entry.dart';

import '../database/library.dart';
import '../services/gemini.dart';
import '../widgets/guide_view.dart';
import 'settings.dart';
import '../widgets/landscape.dart';

class Discover extends StatefulWidget {
  final Library library;
  const Discover(this.library, {super.key});

  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  static const accent = Color(0xffff626a);
  static const tabs = ['Home', 'Search', 'Watchlist', 'History'];
  final saved = <TitleEntry>{};
  final watched = <TitleEntry>{};
  final keys = Credentials();
  List<TitleEntry> recent = [];
  bool loading = true, failed = false, writing = false, looking = false;

  String note = '';
  final search = TextEditingController();
  int tab = 0;
  int pick = 0;
  String filter = 'All';

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      final rows = await widget.library.load();
      final fresh = await widget.library.recent();
      if (!mounted) {
        return;
      }
      setState(() {
        recent = fresh;
        saved.clear();
        watched.clear();
        rows.forEach((title, state) {
          (state == 'saved' ? saved : watched).add(title);
        });
        loading = false;
        failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> change(TitleEntry item, String? state) async {
    if (writing) {
      return;
    }
    setState(() => writing = true);
    try {
      await widget.library.put(item, state);
      if (!mounted) {
        return;
      }
      setState(() {
        saved.remove(item);
        watched.remove(item);
        if (state == 'saved') {
          saved.add(item);
        }
        if (state == 'watched') {
          watched.add(item);
        }
        pick = 0;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Try again.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => writing = false);
      }
    }
  }

  List<Hit> hits = [];
  bool searched = false;

  Future<void> lookup({bool refresh = false}) async {
    if (looking || writing) {
      return;
    }
    final query = search.text.trim();
    if (query.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      looking = true;
      note = '';
      searched = true;
      hits = [];
    });
    try {
      if (query.length > 220) {
        throw const TmdbProblem('Use a shorter title.');
      }
      hits = await Catalog.search(query, refresh: refresh);
      note = hits.isEmpty
          ? 'No matching TMDB titles. Try another spelling.'
          : 'TMDB · Choose a title for details';
    } on TmdbProblem catch (e) {
      note = e.message;
    } catch (_) {
      note = 'TMDB unavailable. Check saved results below.';
    }
    if (mounted) {
      setState(() => looking = false);
    }
  }

  Future<void> openHit(Hit hit) async {
    if (looking || writing) {
      return;
    }
    setState(() => looking = true);
    TitleEntry? title;
    try {
      final g = await Catalog.open(hit, widget.library);
      title = TitleEntry.fromGuide(g);
      if (mounted) {
        await restore();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is TmdbProblem ? e.message : 'Could not load this title. Check your network and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => looking = false);
      }
    }
    if (mounted && title != null) {
      details(title);
    }
  }

  Future<void> mood() async {
    final chosen = await Navigator.of(context).push<Hit>(
      MaterialPageRoute<Hit>(builder: (_) => MoodPage(watched.toList())),
    );
    if (mounted && chosen != null) {
      await openHit(chosen);
    }
  }

  Future<void> settings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => SettingsPage(keys, widget.library)),
    );
    if (mounted) {
      setState(() {
        note = '';
        hits = [];
        searched = false;
      });
      await restore();
    }
  }

  void resetResult() => setState(() {
    hits = [];
    searched = false;
    note = '';
  });

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void switchTab(int index) {
    FocusScope.of(context).unfocus();
    setState(() => tab = index);
  }

  void details(TitleEntry item) {
    if (writing || looking) {
      return;
    }
    final known = <TitleEntry>{...saved, ...watched}.where((v) {
      final a = v.guide;
      final b = item.guide;
      if (a == null || b == null) {
        return v.id == item.id;
      }
      return a.tmdbId != null && b.tmdbId != null
          ? v.id == item.id
          : matchesGuide(a, b);
    }).toList();
    final stored = known.length == 1 ? known.single : item;
    final seen = watched.contains(stored);
    final bookmarked = saved.contains(stored);
    final guide = item.guide;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (page) {
          void update(String? next) {
            Navigator.pop(page);
            change(stored, next);
          }

          void prepareSearch(String text) {
            Navigator.pop(page);
            if (!mounted) {
              return;
            }
            search.text = text;
            setState(() {
              tab = 1;
              hits = [];
              searched = false;
              note = 'Check the title, then tap Search TMDB.';
            });
          }

          return Scaffold(
            key: const Key('details-page'),
            appBar: AppBar(
              backgroundColor: Colors.black,
              title: Text(
                guide == null ? 'Demo title' : item.type,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 30,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          meta(item),
                          style: const TextStyle(color: Color(0xffffa5ab)),
                        ),
                        const SizedBox(height: 18),
                        if (guide != null)
                          TmdbPanel(guide)
                        else
                          art(item, const SizedBox(height: 100)),
                        const SizedBox(height: 10),
                        if (!seen)
                          FilledButton.icon(
                            key: const Key('save'),
                            icon: Icon(
                              bookmarked
                                  ? Icons.bookmark_remove
                                  : Icons.bookmark_add_outlined,
                            ),
                            label: Text(
                              bookmarked
                                  ? 'Remove from watchlist'
                                  : 'Add to watchlist',
                            ),
                            onPressed: () =>
                                update(bookmarked ? null : 'saved'),
                          ),
                        OutlinedButton.icon(
                          key: const Key('watched'),
                          icon: Icon(seen ? Icons.undo : Icons.done),
                          label: Text(seen ? 'Mark unwatched' : 'Mark watched'),
                          onPressed: () => update(seen ? null : 'watched'),
                        ),
                        if (guide != null && guide.tmdbId != null)
                          HybridGuide(
                            guide,
                            widget.library,
                            keys,
                            prepareSearch,
                          )
                        else if (guide != null)
                          GuideView(guide, onSearch: prepareSearch)
                        else
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Text(
                              item.reason,
                              style: const TextStyle(height: 1.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String meta(TitleEntry item) => [
    if (item.guide != null) item.guide!.year,
    item.type,
    item.genre,
    item.length,
  ].where((v) => v.isNotEmpty).join('  ·  ');

  Widget art(TitleEntry item, Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: CustomPaint(
      painter: Landscape(item.color, item.type == 'Series'),
      child: child,
    ),
  );

  Widget feature(TitleEntry item) => Semantics(
    button: true,
    child: GestureDetector(
      key: const Key('feature'),
      onTap: () => details(item),
      child: art(
        item,
        Stack(
          children: [
            if (item.guide != null)
              Positioned.fill(
                child: TmdbPanel(
                  item.guide!,
                  wide: true,
                  fallback: const SizedBox.shrink(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saved.contains(item)
                        ? 'FROM YOUR WATCHLIST'
                        : 'RECENT SEARCH',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                    ),
                  ),
                  if (item.guide != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: TmdbPanel(
                        item.guide!,
                        fallback: const SizedBox(width: 60, height: 56),
                      ),
                    ),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 32,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(meta(item)),
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Text(
                        'View details',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.arrow_forward, color: accent, size: 18),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget tile(TitleEntry item) => ListTile(
    key: ValueKey(item.id),
    contentPadding: EdgeInsets.zero,
    onTap: () => details(item),
    leading: item.guide == null
        ? art(item, const SizedBox.square(dimension: 52))
        : TmdbPanel(
            item.guide!,
            fallback: art(item, const SizedBox.square(dimension: 52)),
          ),
    title: Text(
      item.title,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    subtitle: Text(
      (item.guide == null
              ? 'Demo · '
              : item.guide!.tmdbId != null
              ? 'TMDB · '
              : 'AI · ') +
          meta(item),
    ),
    trailing: Icon(
      watched.contains(item)
          ? Icons.check_circle_outline
          : saved.contains(item)
          ? Icons.bookmark
          : Icons.chevron_right,
      color: accent,
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (loading || failed) {
      return Scaffold(
        body: Center(
          child: loading
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: restore,
                  child: const Text('Retry opening local library'),
                ),
        ),
      );
    }
    final query = search.text.trim().toLowerCase();

    final local = <TitleEntry>{...saved, ...watched, ...recent};
    bool alreadySeen(TitleEntry entry) {
      if (watched.contains(entry)) {
        return true;
      }
      final g = entry.guide;
      if (g == null) {
        return false;
      }
      return watched.any((w) {
        final other = w.guide;
        return other != null &&
            (other.tmdbId == null || g.tmdbId == null) &&
            matchesGuide(g, other);
      });
    }

    final items = switch (tab) {
      0 =>
        {...saved, ...recent}
            .where(
              (item) =>
                  item.guide != null &&
                  !alreadySeen(item) &&
                  (filter == 'All' || item.type == filter),
            )
            .toList(),
      1 =>
        local
            .where(
              (item) =>
                  item.guide != null &&
                  (item.title.toLowerCase().contains(query) ||
                      item.genre.toLowerCase().contains(query) ||
                      normalize('${item.title} (${item.guide!.year})')
                          .contains(query)),
            )
            .toList(),
      2 => saved.toList().reversed.toList(),
      _ => watched.toList().reversed.toList(),
    };
    final current = items.isEmpty ? null : items[pick % items.length];
    const empty = [
      'No unwatched picks here yet. Search for a title or try another filter.',
      'No matches on this phone.',
      'Open a title and tap Add to watchlist to save it here.',
      'Tap Mark watched on a title to see it here.',
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text(
          'ReelBeli',
          style: TextStyle(color: accent, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: looking || writing ? null : settings,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          key: ValueKey(tab),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Text(
              tab == 0 ? 'What to watch?' : tabs[tab],
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (writing || looking) const LinearProgressIndicator(),
            if (tab == 1) ...[
              TextField(
                enabled: !looking,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => lookup(),
                key: const Key('query'),
                controller: search,
                onChanged: (_) => resetResult(),
                decoration: InputDecoration(
                  hintText: 'Title and year, or local genre',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      search.clear();
                      resetResult();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                key: const Key('lookup'),
                onPressed: looking || writing || query.isEmpty
                    ? null
                    : () => lookup(),
                icon: const Icon(Icons.search),
                label: const Text('Search TMDB'),
              ),
              const Text(
                'Typing filters this phone. Submit to search TMDB. AI guides are optional.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              if (note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(note, style: const TextStyle(color: accent)),
                ),
              for (final hit in hits)
                ResultCard(
                  hit,
                  key: ValueKey('search/${hit.key}'),
                  onTap: looking || writing ? null : () => openHit(hit),
                ),
              if (searched && !looking)
                TextButton(
                  onPressed: () => lookup(refresh: true),
                  child: const Text('Refresh TMDB results'),
                ),
              const Divider(height: 30),
              const Text('On this phone'),
            ],
            if (tab == 0) ...[
              FilledButton.tonalIcon(
                key: const Key('mood'),
                onPressed: looking || writing ? null : mood,
                icon: const Icon(Icons.tune),
                label: const Text('Pick for my mood'),
              ),
              const SizedBox(height: 12),
              const Text(
                'From your watchlist and recent searches',
                style: TextStyle(color: Colors.white70),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final type in ['All', 'Movie', 'Series'])
                    ChoiceChip(
                      label: Text(type == 'Movie' ? 'Movies' : type),
                      selected: filter == type,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        filter = type;
                        pick = 0;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (current != null)
                feature(current)
              else
                FilledButton.icon(
                  key: const Key('start-search'),
                  onPressed: () => switchTab(1),
                  icon: const Icon(Icons.search),
                  label: const Text('Find a movie or series'),
                ),
              if (items.length > 1)
                OutlinedButton.icon(
                  key: const Key('next'),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Show another pick'),
                  onPressed: () =>
                      setState(() => pick = (pick + 1) % items.length),
                ),
              if (items.length > 1)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text(
                    'More to explore',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
            if (items.isEmpty && (tab != 1 || (hits.isEmpty && !looking)))
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: Text(empty[tab]),
              ),
            for (final item in items)
              if (tab != 0 || item != current) tile(item),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: switchTab,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            label: 'Watchlist',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        ],
      ),
    );
  }
}
