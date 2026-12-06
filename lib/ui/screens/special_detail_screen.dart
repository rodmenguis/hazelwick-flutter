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

/// M5: one special, with claim. Works for signed-out visitors too (deep link).
class SpecialDetailScreen extends ConsumerWidget {
  const SpecialDetailScreen({super.key, required this.specialId});
  final String specialId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(specialDetailProvider(specialId));
    final session = ref.watch(sessionProvider);
    final isCustomer = session?.role == Role.customer;
    final claims = isCustomer ? ref.watch(claimsProvider) : null;

    return Scaffold(
      appBar: AppBar(leading: backButton(context, fallback: session == null ? '/' : '/card')),
      body: SafeArea(
        child: detail.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          error: (e, _) => ListView(
            padding: kPagePad,
            children: [Notice.error(e is AppException ? 'We could not find that special.' : 'Something went wrong. Try again.')],
          ),
          data: (d) => _Body(detail: d, session: session, claimed: claims?.value?.contains(d.special.id) ?? false),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.detail, required this.session, required this.claimed});
  final SpecialDetail detail;
  final Session? session;
  final bool claimed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = detail.special;
    final status = detail.status;
    final (pillBg, pillFg) = switch (status) {
      SpecialStatus.active => (Brand.sageSoft, Brand.sage),
      SpecialStatus.upcoming => (Brand.accentSoft, Brand.primary),
      _ => (Brand.dangerSoft, Brand.danger),
    };
    final reason = switch (status) {
      SpecialStatus.ended || SpecialStatus.withdrawn => AppException.messages['SPECIAL_ENDED']!,
      SpecialStatus.upcoming => AppException.messages['SPECIAL_NOT_ACTIVE']!,
      SpecialStatus.active => '',
    };

    Widget action;
    if (session == null) {
      action = FilledButton(
        key: const Key('join-to-claim'),
        onPressed: () => context.go('/signin?from=${Uri.encodeComponent('/special/${s.id}')}'),
        child: const Text('Join to claim'),
      );
    } else if (session!.role != Role.customer) {
      action = const Notice('Sign in as a customer to claim specials.');
    } else if (claimed) {
      action = FilledButton(
        key: const Key('view-my-code'),
        onPressed: () => viewSpecialCodeFlow(context, ref, s),
        child: const Text('View my code'),
      );
    } else if (status == SpecialStatus.active) {
      action = FilledButton(
        key: const Key('claim-special'),
        onPressed: () => claimSpecialFlow(context, ref, s),
        child: const Text('Claim'),
      );
    } else {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FilledButton(key: Key('claim-disabled'), onPressed: null, child: Text('Claim')),
          const SizedBox(height: 8),
          Text(reason, key: const Key('claim-reason'), style: Type.body(color: Brand.inkMuted, size: 15)),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        SpecialArt(imagePath: s.imagePath, height: 200, borderRadius: BorderRadius.circular(Brand.rCard)),
        const SizedBox(height: 20),
        Row(children: [
          const Pill('Special', icon: Icons.star_rounded),
          const SizedBox(width: 8),
          Pill(specialStatusLabel(status), bg: pillBg, fg: pillFg),
        ]),
        const SizedBox(height: 12),
        Semantics(header: true, child: Text(s.title, style: Type.display(size: 30, height: 1.2))),
        const SizedBox(height: 8),
        Text(s.description, style: Type.body(color: Brand.inkMuted, size: 17)),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded, color: Brand.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(specialAvailability(s), key: const Key('availability'), style: Type.body(w: FontWeight.w600))),
            ],
          ),
        ),
        const SizedBox(height: 24),
        action,
      ],
    );
  }
}
