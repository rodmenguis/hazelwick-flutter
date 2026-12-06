import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/stamp_card.dart';

/// M7: owner numbers (read only). Other owner tabs are shown disabled.
class OwnerNumbersScreen extends ConsumerWidget {
  const OwnerNumbersScreen({super.key});

  static const _skipped = ['Staff', 'Specials', 'Rewards', 'Activity', 'Customers'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numbers = ref.watch(ownerNumbersProvider);
    final session = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Owner', style: Type.title()),
            if (session != null) Text(session.name, style: Type.caption()),
          ],
        ),
        actions: [
          const SettingsButton(),
          TextButton(
            key: const Key('owner-sign-out'),
            onPressed: () => ref.read(sessionProvider.notifier).set(null),
            child: const Text('Sign out'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: Brand.primary,
          onRefresh: () async {
            ref.read(refreshTickProvider.notifier).bump();
            await ref.read(ownerNumbersProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.only(top: 4, bottom: 24),
            children: [
              // Full-bleed strip: tabs run off the right screen edge so it reads as scrollable.
              SizedBox(
                height: 64,
                child: SingleChildScrollView(
                  key: const Key('owner-tabs'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const _Tab(label: 'Numbers', selected: true),
                      for (final t in _skipped) _Tab(label: t, selected: false),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: kPagePad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('open-till'),
                        onPressed: () => context.go('/till'),
                        icon: const Icon(Icons.point_of_sale_rounded, size: 18),
                        label: const Text('Open till'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    asyncBody<OwnerNumbers>(numbers, (n) => _Grid(n: n)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        enabled: selected,
        selected: selected,
        label: selected ? label : '$label, skipped in demo',
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(minWidth: 88, minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Brand.primary : Brand.surfaceAlt.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(Brand.rControl),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Type.label(size: 15, color: selected ? Colors.white : Brand.inkMuted.withValues(alpha: 0.75))),
                if (!selected) Text('Skipped in demo', style: Type.caption(color: Brand.inkMuted.withValues(alpha: 0.7)).copyWith(fontSize: 11, height: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.n});
  final OwnerNumbers n;

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> kids) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < kids.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: kids[i])],
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatTile(label: 'Members', value: '${n.members}', hero: true, highlight: true),
        const SizedBox(height: 10),
        row([
          StatTile(label: 'New this week', value: '${n.newThisWeek}'),
          StatTile(label: 'Active in 30 days', value: '${n.active30d}'),
        ]),
        const SizedBox(height: 10),
        row([
          StatTile(label: 'Stamps today', value: '${n.stampsToday}'),
          StatTile(label: 'Stamps last 7 days', value: '${n.stamps7d}'),
          StatTile(label: 'Stamps last 30 days', value: '${n.stamps30d}'),
        ]),
        const SizedBox(height: 10),
        row([
          StatTile(label: 'Rewards redeemed', value: '${n.rewardsRedeemed}'),
          StatTile(label: 'Birthday treats redeemed', value: '${n.birthdaysRedeemed}'),
          StatTile(label: 'Specials redeemed', value: '${n.specialsRedeemed}'),
        ]),
      ],
    );
  }
}
