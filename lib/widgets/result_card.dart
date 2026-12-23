import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../services/catalog.dart';
import '../services/tmdb.dart';

class ResultCard extends StatefulWidget {
  final Hit hit;
  final String? reason;
  final VoidCallback? onTap;
  const ResultCard(this.hit, {super.key, this.reason, required this.onTap});
  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard> {
  late Future<Uint8List?> image;
  @override
  void initState() {
    super.initState();
    image = Tmdb.thumbnail(widget.hit.poster);
  }

  @override
  void didUpdateWidget(ResultCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hit.poster != widget.hit.poster) {
      image = Tmdb.thumbnail(widget.hit.poster);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hit = widget.hit;
    final fallback = ColoredBox(
      color: const Color(0xff32262a),
      child: Icon(
        hit.tv ? Icons.tv : Icons.movie_outlined,
        color: const Color(0xffffb4b1),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: const Color(0xff19181d),
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 58,
                    height: 87,
                    child: FutureBuilder<Uint8List?>(
                      future: image,
                      key: ValueKey(hit.poster),
                      builder: (context, snapshot) {
                        final bytes = snapshot.data;
                        if (bytes == null) {
                          return fallback;
                        }
                        return Image.memory(
                          bytes,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => fallback,
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        children: [
                          Text(
                            hit.type,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            hit.score > 0
                                ? '★ ${hit.score.toStringAsFixed(1)}/10'
                                : 'Unrated',
                            style: const TextStyle(
                              color: Color(0xffffd37a),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      if (widget.reason != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            widget.reason!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xffffb4b1),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: Colors.white70,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
