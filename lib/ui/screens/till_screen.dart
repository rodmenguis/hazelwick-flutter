import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';

/// M6: staff till. Find a member or a one-time code, credit stamps, redeem.
class TillScreen extends ConsumerStatefulWidget {
  const TillScreen({super.key});

  @override
  ConsumerState<TillScreen> createState() => _TillScreenState();
}

class _TillScreenState extends ConsumerState<TillScreen> {
  final _input = TextEditingController();
  LookupResult? _result;
  RedeemResult? _redeemed;
  String? _error;
  String? _success;
  int _qty = 1;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _result = null;
      _redeemed = null;
      _error = null;
      _success = null;
      _qty = 1;
      _input.clear();
    });
  }

  Future<void> _lookup([String? code]) async {
    final text = (code ?? _input.text).trim();
    if (text.isEmpty) {
      setState(() => _error = 'Type a code first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(repositoryProvider).lookup(text);
      if (!mounted) return;
      setState(() {
        _result = r;
        _redeemed = null;
        _qty = 1;
        if (r is CodeLookup && r.redeemed) _error = AppException.messages['ALREADY_REDEEMED'];
      });
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askConfirm(String message) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm it is you'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: Type.body(size: 15)),
            const SizedBox(height: 16),
            TextField(
              key: const Key('confirm-code'),
              controller: c,
              autofocus: true,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Your code'),
              onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm-ok'),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _mutateMember(
    MemberLookup m,
    Future<String> Function(String? confirm) action,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      String? confirm;
      while (true) {
        try {
          final msg = await action(confirm);
          ref.read(refreshTickProvider.notifier).bump();
          await _refreshMember(m);
          if (mounted) setState(() => _success = msg);
          return;
        } on AppException catch (e) {
          if (e.token == 'CONFIRM_REQUIRED' && confirm == null && mounted) {
            final entered = await _askConfirm(e.message);
            if (entered == null || entered.isEmpty) {
              if (mounted) setState(() => _error = e.message);
              return;
            }
            confirm = entered;
            continue;
          }
          rethrow;
        }
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshMember(MemberLookup m) async {
    final r = await ref.read(repositoryProvider).lookup(m.member.memberCode);
    if (mounted) setState(() => _result = r);
  }

  Future<void> _credit(MemberLookup m) => _mutateMember(m, (confirm) async {
        final qty = _qty;
        await ref.read(repositoryProvider).creditStamps(m.member.memberCode, qty, confirmCode: confirm);
        if (mounted) setState(() => _qty = 1);
        return qty == 1 ? 'Stamp credited to ${m.member.fullName}.' : '$qty stamps credited to ${m.member.fullName}.';
      });

  Future<void> _undo(MemberLookup m) => _mutateMember(m, (confirm) async {
        await ref.read(repositoryProvider).undoLastStamp(m.member.memberCode, confirmCode: confirm ?? '');
        return 'Last stamp removed from ${m.member.fullName}.';
      });

  Future<void> _redeem(CodeLookup c) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(repositoryProvider).redeemCode(c.code.code);
      ref.read(refreshTickProvider.notifier).bump();
      if (mounted) setState(() => _redeemed = r);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leading: session?.role == Role.owner
            ? IconButton(
                key: const Key('till-numbers'),
                tooltip: 'Back to numbers',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/owner/numbers'),
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Till', style: Type.title()),
            if (session != null) Text(session.name, key: const Key('till-staff-name'), style: Type.caption()),
          ],
        ),
        actions: [
          const SettingsButton(),
          TextButton(
            key: const Key('till-sign-out'),
            onPressed: () => ref.read(sessionProvider.notifier).set(null),
            child: const Text('Sign out'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (_redeemed != null)
              _RedeemedCard(result: _redeemed!, onNext: _clear)
            else if (result is MemberLookup)
              ..._memberView(result)
            else if (result is CodeLookup)
              ..._codeView(result)
            else
              ..._home(),
          ],
        ),
      ),
    );
  }

  List<Widget> _home() => [
        const SizedBox(height: 8),
        Semantics(header: true, child: Text('Next customer, please', style: Type.display())),
        const SizedBox(height: 8),
        Text('Type the member code from their card, or a reward code.', style: Type.body(color: Brand.inkMuted)),
        const SizedBox(height: 24),
        TextField(
          key: const Key('till-code'),
          controller: _input,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          style: Type.code(size: 20),
          decoration: const InputDecoration(labelText: 'Code', hintText: '482 193 or RDM-XXXX'),
          onSubmitted: (_) => _lookup(),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[Notice.error(_error!), const SizedBox(height: 16)],
        FilledButton(key: const Key('till-lookup'), onPressed: _busy ? null : _lookup, child: const Text('Look up')),
      ];

  List<Widget> _memberView(MemberLookup m) {
    final shown = math.min(m.balance.currentStamps, m.stampsPerCard);
    final max = math.max(1, m.maxStampsPerOrder);
    return [
      SurfaceCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.member.fullName, key: const Key('till-member-name'), style: Type.display(size: 28, height: 1.2)),
            const SizedBox(height: 4),
            Text(formatMemberCode(m.member.memberCode), key: const Key('till-member-code'), style: Type.code(size: 20, color: Brand.inkMuted)),
            const SizedBox(height: 20),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _Fact(label: 'Stamps', value: ofCard(shown, m.stampsPerCard), valueKey: const Key('till-stamps'))),
                  const SizedBox(width: 8),
                  Expanded(child: _Fact(label: 'Rewards available', value: '${m.balance.rewardsAvailable}', valueKey: const Key('till-rewards'))),
                  const SizedBox(width: 8),
                  Expanded(child: _Fact(label: 'To next treat', value: '${m.toNextTreat}', valueKey: const Key('till-next'))),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_success != null) ...[Notice.success(_success!), const SizedBox(height: 12)],
      if (_error != null) ...[Notice.error(_error!), const SizedBox(height: 12)],
      SurfaceCard(
        child: Row(
          children: [
            Expanded(child: Text('How many stamps?', style: Type.label())),
            IconButton.outlined(
              key: const Key('qty-minus'),
              tooltip: 'Fewer stamps',
              onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 48,
              child: Text('$_qty', key: const Key('qty-value'), textAlign: TextAlign.center, style: Type.display(size: 24, height: 1.2)),
            ),
            IconButton.outlined(
              key: const Key('qty-plus'),
              tooltip: 'More stamps',
              onPressed: _qty < max ? () => setState(() => _qty++) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        key: const Key('credit-stamp'),
        onPressed: _busy ? null : () => _credit(m),
        child: Text(_qty > 1 ? 'Credit $_qty stamps' : 'Credit stamp'),
      ),
      const SizedBox(height: 12),
      OutlinedButton(key: const Key('undo-stamp'), onPressed: _busy ? null : () => _undo(m), child: const Text('Undo last stamp')),
      const SizedBox(height: 4),
      TextButton(key: const Key('till-cancel'), onPressed: _busy ? null : _clear, child: const Text('Cancel')),
    ];
  }

  List<Widget> _codeView(CodeLookup c) {
    return [
      SurfaceCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Pill(codeKindLabel(c.code.kind), icon: Icons.local_cafe_outlined),
            const SizedBox(height: 12),
            Text(c.label, key: const Key('till-code-label'), style: Type.display(size: 28, height: 1.2)),
            const SizedBox(height: 4),
            Text(c.memberName, key: const Key('till-code-member'), style: Type.body(color: Brand.inkMuted, size: 17)),
            const SizedBox(height: 8),
            Text(c.code.code, style: Type.code(size: 18, color: Brand.inkMuted)),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[Notice.error(_error!), const SizedBox(height: 12)],
      if (!c.redeemed)
        FilledButton(key: const Key('mark-redeemed'), onPressed: _busy ? null : () => _redeem(c), child: const Text('Mark as redeemed')),
      const SizedBox(height: 4),
      TextButton(key: const Key('till-cancel'), onPressed: _busy ? null : _clear, child: Text(c.redeemed ? 'Next customer' : 'Cancel')),
    ];
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, required this.valueKey});
  final String label;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(color: Brand.cream, borderRadius: BorderRadius.circular(Brand.rControl), border: Border.all(color: Brand.line)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, key: valueKey, style: Type.display(size: 24, height: 1.2, color: Brand.primary)),
            ),
            const SizedBox(height: 2),
            Text(label, style: Type.caption()),
          ],
        ),
      );
}

class _RedeemedCard extends StatelessWidget {
  const _RedeemedCard({required this.result, required this.onNext});
  final RedeemResult result;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SurfaceCard(
            color: Brand.sageSoft,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Brand.sage, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text('Redeemed', key: const Key('till-redeemed'), style: Type.display(size: 30, height: 1.2)),
                const SizedBox(height: 4),
                Text(result.label, style: Type.body(w: FontWeight.w700, size: 18)),
                Text(result.memberName, style: Type.body(color: Brand.inkMuted)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(key: const Key('till-next-customer'), onPressed: onNext, child: const Text('Next customer')),
        ],
      );
}
