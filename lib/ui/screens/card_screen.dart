import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../widgets/actions.dart';
import '../widgets/common.dart';
import '../widgets/glyphs.dart';
import '../widgets/stamp_card.dart';

/// M3: customer home.
class CardScreen extends ConsumerWidget {
  const CardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final balance = ref.watch(balanceProvider);
    final settings = ref.watch(settingsProvider);
    final specials = ref.watch(activeSpecialsProvider);
    final claims = ref.watch(claimsProvider);
    final activity = ref.watch(recentActivityProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: Brand.primary,
          onRefresh: () async {
            ref.read(refreshTickProvider.notifier).bump();
            await ref.read(balanceProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Welcome back', style: Type.caption(color: Brand.primary, w: FontWeight.w700)),
                        Semantics(
                          header: true,
                          child: Text(
                            me.hasValue ? 'Hi, ${me.requireValue.firstName}' : 'Hi',
                            key: const Key('greeting'),
                            style: Type.display(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SettingsButton(),
                ],
              ),
              const SizedBox(height: 20),
              if (balance.hasValue && settings.hasValue)
                StampCard(
                  filled: balance.requireValue.currentStamps.clamp(0, settings.requireValue.stampsPerCard),
                  total: settings.requireValue.stampsPerCard,
                  rewardName: settings.requireValue.rewardName,
                )
              else if (balance.hasError)
                Notice.error(balance.error is AppException ? (balance.error as AppException).message : 'We could not load your card.')
              else
                const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
              const SizedBox(height: 24),
              const SectionTitle('Specials'),
              asyncBody<List<SpecialDetail>>(specials, (list) {
                if (list.isEmpty) return const Notice('No specials running right now. Check back soon.');
                final claimed = claims.value ?? const <String>{};
                return SizedBox(
                  height: 324,
                  child: ListView.separated(
                    key: const Key('specials-carousel'),
                    clipBehavior: Clip.none,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => _SpecialTile(special: list[i].special, claimed: claimed.contains(list[i].special.id)),
                  ),
                );
              }),
              const SizedBox(height: 24),
              const SectionTitle('Recent activity'),
              asyncBody<List<ActivityItem>>(activity, (items) {
                if (items.isEmpty) return const Notice('No activity yet. Your first stamp will show up here.');
                return SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(),
                        ActivityRow(item: items[i], now: now),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecialTile extends ConsumerWidget {
  const _SpecialTile({required this.special, required this.claimed});
  final Special special;
  final bool claimed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 264,
      child: Material(
        color: Brand.surface,
        borderRadius: BorderRadius.circular(Brand.rCard),
        elevation: 0,
        child: InkWell(
          key: Key('special-tile-${special.id}'),
          borderRadius: BorderRadius.circular(Brand.rCard),
          onTap: () => context.push('/special/${special.id}'),
          child: Ink(
            decoration: BoxDecoration(
              color: Brand.surface,
              borderRadius: BorderRadius.circular(Brand.rCard),
              border: Border.all(color: Brand.line.withValues(alpha: 0.6)),
              boxShadow: Brand.shadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SpecialArt(
                  imagePath: special.imagePath,
                  height: 96,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Brand.rCard)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Pill('Special', icon: Icons.star_rounded),
                        const SizedBox(height: 8),
                        Text(special.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Type.section()),
                        const SizedBox(height: 2),
                        Text(special.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: Type.body(color: Brand.inkMuted, size: 14)),
                        const Spacer(),
                        Text(specialEndLabel(special), style: Type.caption()),
                        const SizedBox(height: 8),
                        claimed
                            ? OutlinedButton(
                                key: Key('view-${special.id}'),
                                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                                onPressed: () => viewSpecialCodeFlow(context, ref, special),
                                child: const Text('View code'),
                              )
                            : FilledButton(
                                key: Key('claim-${special.id}'),
                                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                                onPressed: () => claimSpecialFlow(context, ref, special),
                                child: const Text('Claim'),
                              ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.item, required this.now});
  final ActivityItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = switch (item.kind) {
      ActivityKind.stamp => (null, Brand.accentSoft, Brand.primary),
      ActivityKind.undo => (Icons.undo_rounded, Brand.surfaceAlt, Brand.inkMuted),
      ActivityKind.reward => (Icons.card_giftcard_rounded, Brand.sageSoft, Brand.sage),
      ActivityKind.special => (Icons.star_rounded, Brand.accentSoft, Brand.primary),
      ActivityKind.birthday => (Icons.cake_outlined, Brand.accentSoft, Brand.primary),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: icon == null ? Glyph(GlyphKind.bun, size: 20, color: fg) : Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: Type.label(size: 15)),
                Text(relativeTime(item.at, now), style: Type.caption(w: FontWeight.w400)),
              ],
            ),
          ),
          if (item.delta != null)
            Text(
              item.delta! > 0 ? '+${item.delta}' : '${item.delta}',
              style: Type.label(color: item.delta! > 0 ? Brand.primary : Brand.inkMuted),
            ),
        ],
      ),
    );
  }
}
