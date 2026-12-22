import 'package:material_ui/material_ui.dart';

import '../models/title_entry.dart';
import '../widgets/landscape.dart';

class Discover extends StatefulWidget {
  const Discover({super.key});

  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  static const accent = Color(0xffff626a);
  static const tabs = ['Home', 'Search', 'Watchlist', 'History'];
  final saved = <TitleEntry>{};
  final watched = <TitleEntry>{};
  final search = TextEditingController();
  int tab = 0;
  int pick = 0;
  String filter = 'All';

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
    final seen = watched.contains(item);
    final bookmarked = saved.contains(item);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item.title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(meta(item), style: const TextStyle(color: accent)),
              const SizedBox(height: 18),
              Text(
                item.reason,
                style: const TextStyle(height: 1.55, fontSize: 16),
              ),
              const SizedBox(height: 22),
              if (!seen)
                FilledButton.icon(
                  key: const Key('save'),
                  icon: Icon(
                    bookmarked
                        ? Icons.bookmark_remove
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    bookmarked ? 'Remove from watchlist' : 'Add to watchlist',
                  ),
                  onPressed: () {
                    setState(() {
                      if (bookmarked) {
                        saved.remove(item);
                      } else {
                        saved.add(item);
                      }
                    });
                    Navigator.pop(sheet);
                  },
                ),
              OutlinedButton.icon(
                key: const Key('watched'),
                icon: Icon(seen ? Icons.undo : Icons.done),
                label: Text(seen ? 'Mark unwatched' : 'Mark watched'),
                onPressed: () {
                  setState(() {
                    if (seen) {
                      watched.remove(item);
                    } else {
                      saved.remove(item);
                      watched.add(item);
                    }
                    pick = 0;
                  });
                  Navigator.pop(sheet);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String meta(TitleEntry item) =>
      [item.type, item.genre, item.length].join('  ·  ');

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
              const Text(
                'TONIGHT’S PICK',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 96),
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

  Widget tile(TitleEntry item) => ListTile(
    key: ValueKey(item.title),
    contentPadding: EdgeInsets.zero,
    onTap: () => details(item),
    leading: art(item, const SizedBox.square(dimension: 52)),
    title: Text(
      item.title,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    subtitle: Text(meta(item)),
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
    final query = search.text.trim().toLowerCase();
    final items = switch (tab) {
      0 =>
        catalog
            .where(
              (item) =>
                  !watched.contains(item) &&
                  (filter == 'All' || item.type == filter),
            )
            .toList(),
      1 =>
        catalog
            .where(
              (item) =>
                  item.title.toLowerCase().contains(query) ||
                  item.genre.toLowerCase().contains(query),
            )
            .toList(),
      2 => saved.toList().reversed.toList(),
      _ => watched.toList().reversed.toList(),
    };
    final current = items.isEmpty ? null : items[pick % items.length];
    const empty = [
      'All caught up. Try another filter or revisit History.',
      'No matches in the demo. Try Blue Orbit or Mystery.',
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
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Offline demo'),
                content: const Text(
                  'These six titles are fictional. Picks rotate through unwatched titles. Your lists reset when you restart the app.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
            child: const Text('Demo info'),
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
            if (tab == 1)
              TextField(
                key: const Key('query'),
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Title or genre',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(search.clear),
                  ),
                ),
              ),
            if (tab == 0) ...[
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
              if (current != null) feature(current),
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
            if (items.isEmpty)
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
