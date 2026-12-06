import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'glyphs.dart';

/// "Hazelwick" over "PANTRY" with an accent dot above the i.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 36, this.color = Brand.primary, this.center = false});
  final double size;
  final Color color;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final style = Type.display(size: size, height: 1.05, color: color);
    return Semantics(
      label: 'Hazelwick Pantry',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(style: style, children: [
                const TextSpan(text: 'Hazelw'),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Text('ı', style: style),
                      Positioned(
                        top: size * 0.2,
                        child: Container(
                          width: size * 0.13,
                          height: size * 0.13,
                          decoration: const BoxDecoration(color: Brand.accent, shape: BoxShape.circle),
                        ),
                      ),
                    ],
                  ),
                ),
                const TextSpan(text: 'ck'),
              ]),
            ),
            Text(
              'PANTRY',
              style: Type.body(size: size * 0.3, w: FontWeight.w700, color: color)
                  .copyWith(letterSpacing: size * 0.06, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small bun-in-rounded-square mark used as the in-app logo.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Brand.primary, borderRadius: BorderRadius.circular(size * 0.28)),
        alignment: Alignment.center,
        child: Glyph(GlyphKind.bun, size: size * 0.6, color: Brand.cream),
      );
}
