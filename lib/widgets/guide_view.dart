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
    final available = modes.keys.where((k) => groups[k]!.isNotEmpty).toList();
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
        if (active != null) ...[
          heading('Watch order'),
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
          for (final (index, line) in groups[active]!.indexed)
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
        for (final k in ['prequels', 'sequels', 'spinoffs', 'similar'])
          if (groups[k]!.isNotEmpty) ...[
            heading(
              k == 'prequels' ? 'Earlier entries & prequels' : sections[k]!,
            ),
            for (final line in groups[k]!) entry(line),
          ],
      ],
    );
  }
}
