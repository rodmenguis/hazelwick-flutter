import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'common.dart';
import 'glyphs.dart';

/// The customer's stamp card: `total` slots, `filled` of them stamped.
/// A newly filled slot drops in (350 ms, slight overshoot); a full card unlocks.
class StampCard extends StatefulWidget {
  const StampCard({super.key, required this.filled, required this.total, required this.rewardName});
  final int filled;
  final int total;
  final String rewardName;

  @override
  State<StampCard> createState() => _StampCardState();
}

class _StampCardState extends State<StampCard> {
  int _animateFrom = -1; // slots with index in [_animateFrom, filled) animate in

  @override
  void didUpdateWidget(StampCard old) {
    super.didUpdateWidget(old);
    if (widget.filled > old.filled) {
      _animateFrom = old.filled;
    } else {
      _animateFrom = -1;
    }
  }

  int get _columns => widget.total <= 12 ? 4 : (widget.total <= 20 ? 5 : 6);

  @override
  Widget build(BuildContext context) {
    final total = widget.total;
    final filled = widget.filled.clamp(0, total);
    final unlocked = filled >= total;
    final remaining = total - filled;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Stamp card, $filled of $total stamps${unlocked ? ', reward ready' : ''}',
      child: AnimatedContainer(
        key: const Key('stamp-card'),
        duration: reduce ? Duration.zero : Brand.motion,
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Brand.surface,
          borderRadius: BorderRadius.circular(Brand.rCard),
          border: Border.all(color: unlocked ? Brand.primary : Brand.line.withValues(alpha: 0.6), width: unlocked ? 2 : 1),
          boxShadow: unlocked
              ? [BoxShadow(color: Brand.accent.withValues(alpha: 0.45), blurRadius: 28, spreadRadius: 2), ...Brand.shadow]
              : Brand.shadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Your stamp card', style: Type.section())),
                if (unlocked)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduce ? 1 : 0.7, end: 1),
                    duration: reduce ? Duration.zero : Brand.stampDrop,
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: const Pill('Reward ready', bg: Brand.primary, fg: Colors.white, icon: Icons.auto_awesome_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: _columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (var i = 0; i < total; i++)
                  _Slot(
                    key: ValueKey('slot-$i'),
                    filled: i < filled,
                    animate: !reduce && _animateFrom >= 0 && i >= _animateFrom && i < filled,
                    delay: Duration(milliseconds: (i - _animateFrom) * 60),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('$filled of $total', key: const Key('stamp-caption'), style: Type.display(size: 24, height: 1.2, color: Brand.primary)),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.rewardName, style: Type.body(color: Brand.inkMuted, w: FontWeight.w600))),
              ],
            ),
            if (!unlocked) ...[
              const SizedBox(height: 4),
              Text('$remaining more ${remaining == 1 ? 'stamp' : 'stamps'} to unlock your treat.', style: Type.caption(w: FontWeight.w400)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({super.key, required this.filled, required this.animate, required this.delay});
  final bool filled;
  final bool animate;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (!filled) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Brand.surfaceAlt,
          border: Border.all(color: Brand.line, width: 2),
        ),
      );
    }
    final disc = LayoutBuilder(
      builder: (context, c) => Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Brand.accent),
        alignment: Alignment.center,
        child: Glyph(GlyphKind.bun, size: c.biggest.shortestSide * 0.46, color: Brand.primary),
      ),
    );
    if (!animate) return disc;
    final total = const Duration(milliseconds: 350);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total + delay,
      curve: Interval(delay.inMilliseconds / (total + delay).inMilliseconds, 1, curve: Curves.easeOutBack),
      builder: (_, v, child) => Transform.scale(scale: v.clamp(0.0, 1.3), child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
      child: disc,
    );
  }
}

/// Short helper reused by tiles: label over big number.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.highlight = false, this.hero = false});
  final String label;
  final String value;
  final bool highlight;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final bg = highlight ? Brand.primary : Brand.surface;
    final fg = highlight ? Colors.white : Brand.ink;
    final sub = highlight ? Brand.accentSoft : Brand.inkMuted;
    return Semantics(
      container: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.all(hero ? 20 : 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(Brand.rCard),
            boxShadow: Brand.shadow,
            border: Border.all(color: highlight ? Brand.primary : Brand.line.withValues(alpha: 0.6)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: Type.display(size: hero ? 48 : 30, height: 1.1, color: fg)),
              ),
              const SizedBox(height: 4),
              Text(label, style: Type.caption(color: sub, w: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
