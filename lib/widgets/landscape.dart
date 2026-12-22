import 'package:material_ui/material_ui.dart';

// Draw the artwork at the size of its card, including small list thumbnails.
class Landscape extends CustomPainter {
  final int seed;
  final bool night;
  const Landscape(this.seed, this.night);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sky = Color(seed);
    final paint = Paint();
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(sky, Colors.black, .73)!,
            sky,
            const Color(0xff16131e),
          ],
        ).createShader(rect),
    );
    paint.shader = null;
    paint.color = const Color(0x99ffffff);
    for (int i = 0; i < 43; i++) {
      canvas.drawCircle(
        Offset(
          ((i * 71 + seed) % 149) * w / 149,
          ((i * i + 13 * i) % 101) * h / 200,
        ),
        i % 4 == 0 ? 1 : .55,
        paint,
      );
    }
    final sun = Offset(w * .72, h * .34);
    canvas.drawCircle(
      sun,
      size.shortestSide * .19,
      paint..color = night ? const Color(0xffcdf1ff) : const Color(0xffffdfad),
    );
    if (night) {
      canvas.drawCircle(
        sun.translate(w * .04, -h * .04),
        size.shortestSide * .165,
        paint..color = Color.lerp(sky, Colors.black, .46)!,
      );
    }
    for (int layer = 0; layer < 3; layer++) {
      final ridge = Path()..moveTo(0, h);
      for (int i = 0; i <= 18; i++) {
        final bump = ((i * 37 + seed + layer * 11) % 17) / 100;
        ridge.lineTo(
          i * w / 18,
          h * (.32 + layer * .13 + bump + (i % 5) * .023),
        );
      }
      ridge.lineTo(w, h);
      ridge.close();
      canvas.drawPath(
        ridge,
        paint..color = Color.lerp(sky, Colors.black, .46 + layer * .21)!,
      );
    }
    canvas.drawRect(
      rect,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xf50b0b10)],
          stops: [.3, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(Landscape oldDelegate) =>
      seed != oldDelegate.seed || night != oldDelegate.night;
}
