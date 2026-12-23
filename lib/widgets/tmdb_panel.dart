import 'package:flutter/foundation.dart' as foundation;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/guide.dart';
import '../services/tmdb.dart';

final _changes = foundation.ValueNotifier<int>(0);

class TmdbSettings extends StatefulWidget {
  const TmdbSettings({super.key});
  @override
  State<TmdbSettings> createState() => _TmdbSettingsState();
}

class _TmdbSettingsState extends State<TmdbSettings> {
  final field = TextEditingController();
  bool busy = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    act(
      () async => (await Tmdb.token()) == null
          ? 'Optional · Not connected'
          : 'Token saved on this phone',
    );
  }

  Future<void> act(Future<String> Function() work) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      message = await work();
    } on TmdbProblem catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Could not finish. Check your connection and device storage.';
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'TMDB search & posters',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Connecting saves your token in secure storage. TMDB receives searches, selected title IDs and genre filters for mood picks. History is ranked on this phone. Posters and backdrops load from TMDB and are cached locally. Related poster requests send the related title.',
      ),
      const SizedBox(height: 12),
      TextField(
        controller: field,
        enabled: !busy,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        decoration: const InputDecoration(
          labelText: 'TMDB API Read Access Token',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      if (busy)
        const LinearProgressIndicator()
      else
        Text(message, style: const TextStyle(color: Color(0xffffabae))),
      FilledButton(
        onPressed: busy
            ? null
            : () => act(() async {
                await Tmdb.verify(field.text);
                if (mounted) {
                  field.clear();
                }
                return 'Connected to TMDB. Token saved.';
              }),
        child: const Text('Verify & save TMDB token'),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => act(() async {
                await Tmdb.remove();
                if (mounted) {
                  field.clear();
                }
                return 'Token removed. Cached cards remain available.';
              }),
        child: const Text('Remove TMDB token'),
      ),
      OutlinedButton(
        onPressed: busy
            ? null
            : () => act(() async {
                await Tmdb.clear();
                _changes.value++;
                return 'TMDB cache cleared. Your lists are unchanged.';
              }),
        child: const Text('Clear TMDB lists, posters & ratings'),
      ),
      const SizedBox(height: 12),
      const Text('Credits · The Movie Database'),
      const Text(
        'This product uses the TMDB API but is not endorsed or certified by TMDB.',
        style: TextStyle(color: Colors.white70),
      ),
      const Divider(height: 32),
    ],
  );
}

class TmdbPanel extends StatefulWidget {
  final Guide guide;
  final Widget? fallback;
  final bool automatic, wide;
  const TmdbPanel(
    this.guide, {
    super.key,
    this.fallback,
    this.automatic = false,
    this.wide = false,
  });
  @override
  State<TmdbPanel> createState() => _TmdbPanelState();
}

class _TmdbPanelState extends State<TmdbPanel> {
  TmdbRow? card;
  bool busy = false;
  String note = '';
  int version = 0;

  @override
  void initState() {
    super.initState();
    _changes.addListener(reload);
    load(online: widget.automatic);
  }

  void reload() {
    load();
  }

  @override
  void dispose() {
    _changes.removeListener(reload);
    super.dispose();
  }

  @override
  void didUpdateWidget(TmdbPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.guide.id != oldWidget.guide.id) {
      card = null;
      load(online: widget.automatic);
    }
  }

  Future<void> load({bool online = false, bool refresh = false}) async {
    final current = ++version;
    final guide = widget.guide;
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final backdrop = widget.wide
          ? await Tmdb.localArt('wide/${guide.id}')
          : null;
      final local = backdrop == null
          ? await Tmdb.read(guide)
          : <String, Object?>{'poster': backdrop};
      if (!mounted || version != current) {
        return;
      }
      card = local;
      if (!online || (local != null && !refresh)) {
        return;
      }
      final key = await Tmdb.token();
      if (!mounted || version != current) {
        return;
      }
      if (key == null) {
        note = 'Connect TMDB in Settings.';
        return;
      }
      await Tmdb.fetch(guide, key);
      _changes.value++;
    } on TmdbProblem catch (e) {
      if (current == version) {
        note = e.message;
      }
    } catch (_) {
      if (current == version) {
        note = 'TMDB unavailable. Try again later.';
      }
    } finally {
      if (mounted && current == version) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = card;
    final image = row?['poster'] as Uint8List?;
    final small = widget.fallback != null;
    final fallback =
        widget.fallback ??
        const SizedBox(
          width: 92,
          height: 138,
          child: Icon(Icons.movie_outlined),
        );
    if (widget.wide) {
      if (image == null) {
        return fallback;
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            image,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            errorBuilder: (context, error, stack) => fallback,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x99000000),
                  Color(0x55000000),
                  Color(0xf509080e),
                ],
                stops: [0, 0.28, 0.85],
              ),
            ),
          ),
        ],
      );
    }
    final art = image == null
        ? fallback
        : ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              image,
              width: small ? 38 : 92,
              height: small ? 56 : 138,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => fallback,
            ),
          );
    if (small) {
      return art;
    }
    final score = row?['score'] as num?;
    final votes = row?['votes'] as int? ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (row != null)
          Row(
            children: [
              art,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      score == null || votes == 0
                          ? 'TMDB · Unrated'
                          : '★ ${score.toStringAsFixed(1)}/10',
                      style: const TextStyle(
                        fontSize: 21,
                        color: Color(0xffffd37a),
                      ),
                    ),
                    Text('$votes TMDB votes'),
                    const SizedBox(height: 8),
                    Text('TMDB · ${row["tmdb"]}'),
                    if (row['imdb'] != null) Text('IMDb · ${row["imdb"]}'),
                    if (image == null) const Text('Poster unavailable'),
                    Text(
                      'Saved ${DateTime.fromMillisecondsSinceEpoch(row["saved"] as int).toString().split(" ").first}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (busy) const LinearProgressIndicator(),
        if (note.isNotEmpty) Text(note),
        TextButton(
          onPressed: busy ? null : () => load(online: true, refresh: true),
          child: Text(
            row == null ? 'Load TMDB poster & rating' : 'Refresh TMDB',
          ),
        ),
      ],
    );
  }
}
