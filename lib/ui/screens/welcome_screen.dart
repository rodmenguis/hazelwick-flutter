import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/glyphs.dart';
import '../widgets/wordmark.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final headline = settings.value?.welcomeHeadline ?? '';
    final per = settings.value?.stampsPerCard ?? 12;
    return Scaffold(
      body: Stack(
        children: [
          // Soft decorative shapes behind the content.
          Positioned(
            top: -90,
            right: -70,
            child: Container(
              width: 260,
              height: 260,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Brand.accentSoft),
            ),
          ),
          Positioned(
            bottom: 120,
            left: -110,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.surfaceAlt.withValues(alpha: 0.9)),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [SettingsButton()],
                        ),
                        const SizedBox(height: 16),
                        const Row(
                          children: [AppMark(size: 52), SizedBox(width: 14), Wordmark(size: 30)],
                        ),
                        const SizedBox(height: 40),
                        _StampStrip(total: per, filled: 7),
                        const SizedBox(height: 32),
                        Semantics(
                          header: true,
                          child: Text(
                            headline,
                            key: const Key('welcome-headline'),
                            style: Type.display(size: 38, height: 1.12),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Get a stamp with every order. Show your card at the till, and your bun is on us.',
                          style: Type.body(color: Brand.inkMuted, size: 17),
                        ),
                        const SizedBox(height: 32),
                        FilledButton(
                          key: const Key('join'),
                          onPressed: () => context.go('/signin'),
                          child: const Text('Join the club'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          key: const Key('have-account'),
                          onPressed: () => context.go('/signin'),
                          child: const Text('I already have an account'),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: Text(
                            'Hazelwick Pantry is a fictional cafe for demos.',
                            style: Type.caption(w: FontWeight.w400),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative mini card: rows of six stamp slots filling the content width, some filled.
class _StampStrip extends StatelessWidget {
  const _StampStrip({required this.total, required this.filled});
  final int total;
  final int filled;

  static const _columns = 6;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final shown = total.clamp(1, 12);
    final rows = (shown / _columns).ceil();
    Widget slot(int i) {
      if (i >= shown) return const SizedBox.shrink();
      final on = i < filled;
      return AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, c) => Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? Brand.accent : Brand.surfaceAlt,
              border: on ? null : Border.all(color: Brand.line, width: 2),
            ),
            child: on ? Glyph(GlyphKind.bun, size: c.biggest.shortestSide * 0.48, color: Brand.primary) : null,
          ),
        ),
      );
    }

    return ExcludeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Brand.surface,
          borderRadius: BorderRadius.circular(Brand.rCard),
          boxShadow: Brand.shadow,
          border: Border.all(color: Brand.line.withValues(alpha: 0.6)),
        ),
        child: Column(
          children: [
            for (var r = 0; r < rows; r++) ...[
              if (r > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  for (var c = 0; c < _columns; c++) ...[
                    if (c > 0) const SizedBox(width: _gap),
                    Expanded(child: slot(r * _columns + c)),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
