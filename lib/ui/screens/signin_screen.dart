import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';

/// M2: demo role picker. No passwords are collected or stored.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  String _memberId = 'mem_001'; // Ava Demo
  String? _error;
  bool _busy = false;

  Future<void> _signIn(Role role) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(repositoryProvider);
      final session = await repo.createSession(role, memberId: role == Role.customer ? _memberId : null);
      await ref.read(sessionProvider.notifier).set(session);
      ref.read(refreshTickProvider.notifier).bump();
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(demoMembersProvider);
    return Scaffold(
      appBar: AppBar(
        leading: backButton(context, fallback: '/'),
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Semantics(header: true, child: Text('Pick a role', style: Type.display())),
            const SizedBox(height: 8),
            Text('This is a demo, so there are no passwords. Choose who you want to be.', style: Type.body(color: Brand.inkMuted)),
            const SizedBox(height: 20),
            if (_error != null) ...[Notice.error(_error!), const SizedBox(height: 16)],
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _RoleHeader(icon: Icons.local_cafe_outlined, title: 'Customer', subtitle: 'Your card, specials and rewards.'),
                  const SizedBox(height: 8),
                  asyncBody<List<MemberSummary>>(members, (list) {
                    final shown = list.take(6).toList();
                    return RadioGroup<String>(
                      groupValue: _memberId,
                      onChanged: (v) => setState(() => _memberId = v ?? _memberId),
                      child: Column(
                        children: [
                          for (final m in shown)
                            RadioListTile<String>(
                              key: Key('member-${m.id}'),
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              activeColor: Brand.primary,
                              value: m.id,
                              title: Text(m.fullName, style: Type.label()),
                              subtitle: Text('Member ${formatMemberCode(m.memberCode)}', style: Type.caption()),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const Key('continue-customer'),
                    onPressed: _busy ? null : () => _signIn(Role.customer),
                    child: const Text('Continue as customer'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _RoleHeader(icon: Icons.point_of_sale_rounded, title: 'Staff', subtitle: 'The till: look up members, credit stamps, redeem codes.'),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    key: const Key('continue-staff'),
                    onPressed: _busy ? null : () => _signIn(Role.staff),
                    child: const Text('Continue as staff'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _RoleHeader(icon: Icons.insights_rounded, title: 'Owner', subtitle: 'The numbers, plus everything staff can do.'),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    key: const Key('continue-owner'),
                    onPressed: _busy ? null : () => _signIn(Role.owner),
                    child: const Text('Continue as owner'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleHeader extends StatelessWidget {
  const _RoleHeader({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Brand.accentSoft, borderRadius: BorderRadius.circular(Brand.rControl)),
            child: Icon(icon, color: Brand.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.section()),
                Text(subtitle, style: Type.caption(w: FontWeight.w400)),
              ],
            ),
          ),
        ],
      );
}
