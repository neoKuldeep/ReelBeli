import 'package:material_ui/material_ui.dart';

import '../models/guide.dart';

class GuideView extends StatelessWidget {
  final Guide guide;
  const GuideView(this.guide, {super.key});
  @override
  Widget build(BuildContext context) {
    final info = guide.info;
    final style = Theme.of(context).textTheme.titleMedium;
    final meta = [
      info['language']!,
      info['creator']!,
    ].where((s) => s.isNotEmpty).join('  ·  ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        const Text(
          'Gemini guide  ·  AI details and viewing orders may be inaccurate.',
          style: TextStyle(color: Color(0xffffabae)),
        ),
        if (meta.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(meta)),
        const SizedBox(height: 12),
        Text(info['summary']!, style: const TextStyle(height: 1.45)),
        for (final section in sections.entries)
          if (guide.groups[section.key]!.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(section.value, style: style),
            const SizedBox(height: 6),
            for (final (i, line) in guide.groups[section.key]!.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  ['release', 'story', 'watch'].contains(section.key)
                      ? '${i + 1}.  $line'
                      : '•  $line',
                ),
              ),
          ],
      ],
    );
  }
}
