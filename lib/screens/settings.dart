import '../widgets/tmdb_panel.dart';

import 'package:material_ui/material_ui.dart';

import '../database/library.dart';
import '../services/gemini.dart';

class SettingsPage extends StatefulWidget {
  final Credentials keys;
  final Library library;
  const SettingsPage(this.keys, this.library, {super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final keyInput = TextEditingController();
  late final model = TextEditingController(text: widget.keys.model);
  bool remember = false;
  bool busy = false;
  String note = 'Checking key status…';

  @override
  void initState() {
    super.initState();
    prepare();
  }

  Future<void> prepare() async {
    await action(() async {
      await widget.keys.loadModel();
      final key = await widget.keys.read();
      if (mounted) {
        model.text = widget.keys.model;
      }
      return key == null
          ? 'No key configured.'
          : 'Key available. Leave the field blank to keep it.';
    });
  }

  Future<void> action(Future<String> Function() work) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      note = await work();
    } on SearchFailure catch (e) {
      note = e.message;
    } catch (_) {
      note = 'Storage unavailable. Please retry.';
    }
    if (mounted) {
      setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    keyInput.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const TmdbSettings(),
          Text(
            'Gemini guides',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Optional. Generating a guide sends the selected title, year, type, available TMDB collection names and guide instructions to Google. Movie search and mood picks do not call Gemini. API charges may apply.',
          ),
          const SizedBox(height: 16),
          Text(note, style: const TextStyle(color: Color(0xffff999e))),
          const SizedBox(height: 16),
          TextField(
            controller: keyInput,
            enabled: !busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: const InputDecoration(
              labelText: 'Your Gemini API key',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: model,
            enabled: !busy,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Model ID',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remember a new key on this phone'),
            subtitle: const Text(
              'Off keeps a new key in memory until restart.',
            ),
            value: remember,
            onChanged: busy ? null : (v) => setState(() => remember = v),
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () => action(() async {
                    final input = keyInput.text.trim();
                    final engine = model.text.trim();
                    if (input.isEmpty) {
                      await widget.keys.changeModel(engine);
                      return 'Model updated. Key unchanged.';
                    }
                    await widget.keys.update(input, engine, remember);
                    if (mounted) {
                      keyInput.clear();
                    }
                    return remember
                        ? 'Key stored in secure storage. Generate a guide to test.'
                        : 'Session key ready. Generate a guide to test.';
                  }),
            child: const Text('Save settings'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => action(() async {
                    await widget.keys.forget();
                    if (mounted) {
                      keyInput.clear();
                    }
                    return 'Key removed from ReelBeli.';
                  }),
            child: const Text('Remove key'),
          ),
          const Divider(height: 32),
          Text('Local storage', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Completed titles stay fresh for six calendar months. Ongoing, upcoming and uncertain titles refresh after seven days. Saved titles keep their own copies.',
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () async {
                    final clear = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear cached titles & AI guides?'),
                        content: const Text(
                          'Watchlist and History will stay. Future searches may need a new API request.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    );
                    if (clear == true && mounted) {
                      await action(() async {
                        await widget.library.clearCache();
                        return 'Search cache cleared.';
                      });
                    }
                  },
            child: const Text('Clear cached titles & AI guides'),
          ),
        ],
      ),
    ),
  );
}
