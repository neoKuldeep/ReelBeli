import 'package:material_ui/material_ui.dart';

import '../services/catalog.dart';
import '../services/tmdb.dart';
import '../models/title_entry.dart';

class MoodPage extends StatefulWidget {
  final List<TitleEntry> history;
  const MoodPage(this.history, {super.key});
  @override
  State<MoodPage> createState() => _MoodPageState();
}

class _MoodPageState extends State<MoodPage> {
  String? choice;
  String note = '';
  bool busy = false;
  List<Pick> results = [];
  Future<void> choose(String mood, {bool refresh = false}) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      choice = mood;
      note = '';
      if (!refresh) {
        results = [];
      }
    });
    try {
      final hits = await Catalog.suggestions(mood, refresh: refresh);
      results = rankPicks(hits, widget.history, mood);
      if (results.isEmpty) {
        note = 'No new matches in this batch. Try another mood.';
      }
    } on TmdbProblem catch (e) {
      note = e.message;
    } catch (_) {
      note = 'Could not reach TMDB. Try a mood you opened before.';
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pick for my mood')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'What feels right today?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            widget.history.any((item) => item.guide != null)
                ? 'Movie picks ranked on this phone using genres from your watched films and series.'
                : 'Start with popular movies. Mark titles watched to personalise future picks.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final mood in moods.keys)
                ChoiceChip(
                  label: Text(mood),
                  selected: choice == mood,
                  onSelected: busy ? null : (_) => choose(mood),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'TMDB receives genre filters. Your history stays on this phone.',
            style: TextStyle(color: Colors.white70),
          ),
          if (busy) const LinearProgressIndicator(),
          if (note.isNotEmpty) Text(note),
          for (final pick in results)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(pick.hit.label),
              subtitle: Text(pick.why),
              trailing: const Icon(Icons.chevron_right),
              onTap: busy ? null : () => Navigator.pop(context, pick.hit),
            ),
          if (choice != null && !busy)
            TextButton(
              onPressed: () => choose(choice!, refresh: true),
              child: const Text('Refresh TMDB picks'),
            ),
        ],
      ),
    ),
  );
}
