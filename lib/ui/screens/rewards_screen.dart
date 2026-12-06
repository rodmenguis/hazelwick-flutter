import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/engine.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../widgets/actions.dart';
import '../widgets/common.dart';
import '../widgets/stamp_card.dart';
import 'card_screen.dart';

/// M4: stats, redeem, codes and history.
class RewardsScreen extends ConsumerStatefulWidget {
  const RewardsScreen({super.key});

  @override
  ConsumerState<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends ConsumerState<RewardsScreen> {
  String? _error;
  bool _busy = false;

  Future<void> _run(Future<Code> Function() action, String label) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await action();
      ref.read(refreshTickProvider.notifier).bump();
      if (mounted) await showCodeSheet(context, code: code.code, label: label);
    } on AppException catch (e) {
      ref.read(refreshTickProvider.notifier).bump();
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(balanceProvider);
    final settings = ref.watch(settingsProvider);
    final codes = ref.watch(codesProvider);
    final history = ref.watch(historyProvider);
    final me = ref.watch(meProvider);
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
                  Expanded(child: Semantics(header: true, child: Text('Rewards', style: Type.display()))),
                  const SettingsButton(),
                ],
              ),
              const SizedBox(height: 16),
              if (balance.hasValue && settings.hasValue) ..._body(balance.requireValue, settings.requireValue, codes, history, me, now)
              else if (balance.hasError)
                Notice.error(balance.error is AppException ? (balance.error as AppException).message : 'We could not load your rewards.')
              else
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(
    Balance b,
    Settings s,
    AsyncValue<List<Code>> codes,
    AsyncValue<List<ActivityItem>> history,
    AsyncValue<Member> me,
    DateTime now,
  ) {
    final canRedeem = b.rewardsAvailable > 0;
    final more = (s.stampsPerCard - b.currentStamps).clamp(0, s.stampsPerCard);
    final birthday = me.hasValue && codes.hasValue && isBirthdayEligible(me.requireValue, codes.requireValue, now);
    return [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: StatTile(label: 'Stamps now', value: '${b.currentStamps}')),
            const SizedBox(width: 10),
            Expanded(child: StatTile(label: 'Total earned', value: '${b.totalEarned}')),
            const SizedBox(width: 10),
            Expanded(child: StatTile(label: 'Rewards available', value: '${b.rewardsAvailable}', highlight: canRedeem)),
          ],
        ),
      ),
      const SizedBox(height: 20),
      if (_error != null) ...[Notice.error(_error!), const SizedBox(height: 12)],
      FilledButton(
        key: const Key('redeem-reward'),
        onPressed: canRedeem && !_busy ? () => _run(ref.read(repositoryProvider).redeemReward, 'Free treat') : null,
        child: const Text('Redeem reward'),
      ),
      if (!canRedeem) ...[
        const SizedBox(height: 8),
        Text('$more more ${more == 1 ? 'stamp' : 'stamps'} to unlock your treat.', key: const Key('redeem-hint'), style: Type.body(color: Brand.inkMuted, size: 15)),
      ],
      if (birthday) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('birthday-treat'),
          icon: const Icon(Icons.cake_outlined),
          onPressed: _busy ? null : () => _run(ref.read(repositoryProvider).claimBirthday, 'Birthday treat'),
          label: const Text('Birthday treat'),
        ),
      ],
      const SizedBox(height: 24),
      const SectionTitle('Your codes'),
      asyncBody<List<Code>>(codes, (list) {
        if (list.isEmpty) return const Notice('No codes yet. Claim a special or redeem a reward and it will show up here.');
        return SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const Divider(),
                CodeRow(
                  code: list[i],
                  now: now,
                  onShow: () async {
                    final label = await labelForCode(ref, list[i]);
                    if (mounted) await showCodeSheet(context, code: list[i].code, label: label);
                  },
                ),
              ],
            ],
          ),
        );
      }),
      const SizedBox(height: 24),
      const SectionTitle('History'),
      asyncBody<List<ActivityItem>>(history, (items) {
        if (items.isEmpty) return const Notice('Nothing here yet.');
        return SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
    ];
  }
}
