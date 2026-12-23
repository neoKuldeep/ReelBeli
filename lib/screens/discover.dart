import '../widgets/tmdb_panel.dart';

import 'package:material_ui/material_ui.dart';

import '../models/title_entry.dart';
import '../models/guide.dart';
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
  Lookup? result;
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
      if (!mounted) return;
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
      if (!mounted) return;
      setState(() {
        saved.remove(item);
        watched.remove(item);
        if (state == 'saved') saved.add(item);
        if (state == 'watched') watched.add(item);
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

  Future<void> lookup({bool refresh = false}) async {
    final query = search.text.trim();
    if (query.length > 160) {
      setState(() {
        note = 'Use a title under 160 characters.';
        result = null;
      });
      return;
    }
    if (looking || writing || query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      looking = true;
      note = '';
      result = null;
    });
    try {
      final reply = await searchTitle(widget.library, query, (q) async {
        final key = await keys.read();
        if (key == null) {
          throw const SearchFailure(
            'Add your Gemini key in Settings to search online.',
          );
        }
        await keys.loadModel();
        return fetchGuide(q, key, keys.model);
      }, refresh: refresh);
      if (!mounted) return;
      result = reply;
      if (reply.guide == null) {
        note = reply.options.isEmpty
            ? 'No confident match. Try the title and year.'
            : 'Choose the title you meant.';
      } else {
        note = reply.savedAt == null
            ? 'Gemini · Saved on this phone'
            : 'From cache · ${reply.savedAt.toString().split(" ").first}';
        if (reply.savedAt == null) {
          await restore();
        }
      }
    } on SearchFailure catch (e) {
      note = e.message;
      try {
        result = await widget.library.cached(query, stale: true);
        if (result != null) {
          note += ' Showing the last saved copy. It may be outdated.';
        }
      } catch (_) {
        note += ' Cache unavailable.';
      }
    } catch (_) {
      note = 'Could not access local storage. Check free space and retry.';
    } finally {
      if (mounted) {
        setState(() => looking = false);
      }
    }
  }

  Future<void> settings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => SettingsPage(keys, widget.library)),
    );
    if (mounted) {
      setState(() {
        note = '';
        result = null;
      });
      await restore();
    }
  }

  void resetResult() => setState(() {
    result = null;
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
    final seen = watched.contains(item);
    final bookmarked = saved.contains(item);
    final guide = item.guide;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (page) {
          void update(String? next) {
            Navigator.pop(page);
            change(item, next);
          }

          void prepareSearch(String text) {
            Navigator.pop(page);
            if (!mounted) {
              return;
            }
            search.text = text;
            setState(() {
              tab = 1;
              result = null;
              note = 'Check the title, then tap Search with Gemini.';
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
                        if (guide != null)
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
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                saved.contains(item) ? 'FROM YOUR WATCHLIST' : 'RECENT SEARCH',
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
                    'Why watch?',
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
      ),
    ),
  );

  Widget tile(TitleEntry item, {bool submitted = false}) => ListTile(
    key: ValueKey(item.id),
    contentPadding: EdgeInsets.zero,
    onTap: () => details(item),
    leading: item.guide == null
        ? art(item, const SizedBox.square(dimension: 52))
        : TmdbPanel(
            item.guide!,
            automatic: submitted,
            fallback: art(item, const SizedBox.square(dimension: 52)),
          ),
    title: Text(
      item.title,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    subtitle: Text((item.guide == null ? 'Demo · ' : 'AI · ') + meta(item)),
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
    final guide = result?.guide;
    final local = <TitleEntry>{...saved, ...watched, ...recent};
    final items = switch (tab) {
      0 =>
        {...saved, ...recent}
            .where(
              (item) =>
                  item.guide != null &&
                  !watched.contains(item) &&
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
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Search with Gemini'),
              ),
              const Text(
                'Typing filters local titles. Submit to check the cache, then ask Google if needed.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              if (note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(note, style: const TextStyle(color: accent)),
                ),
              if (guide != null) ...[
                tile(TitleEntry.fromGuide(guide), submitted: true),
                TextButton.icon(
                  onPressed: looking || writing
                      ? null
                      : () => lookup(refresh: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh from Gemini'),
                ),
              ],
              for (final option in result?.options ?? const <String>[])
                OutlinedButton(
                  onPressed: () {
                    search.text = option;
                    lookup();
                  },
                  child: Text(option),
                ),
              const Divider(height: 30),
              const Text('On this phone'),
            ],
            if (tab == 0) ...[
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
            if (items.isEmpty && (tab != 1 || (result == null && !looking)))
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: Text(empty[tab]),
              ),
            for (final item in items)
              if ((tab != 0 || item != current) &&
                  (tab != 1 ||
                      guide == null ||
                      item.id != TitleEntry.fromGuide(guide).id))
                tile(item),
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
