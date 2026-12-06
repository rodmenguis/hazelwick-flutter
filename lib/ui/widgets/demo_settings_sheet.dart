import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import 'common.dart';

Future<void> showDemoSettings(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const DemoSettingsSheet(),
    );

/// Demo controls: sign out, reset demo data, and the off-by-default "Use server" switch.
class DemoSettingsSheet extends ConsumerStatefulWidget {
  const DemoSettingsSheet({super.key});

  @override
  ConsumerState<DemoSettingsSheet> createState() => _DemoSettingsSheetState();
}

class _DemoSettingsSheetState extends ConsumerState<DemoSettingsSheet> {
  late final TextEditingController _url;
  String? _message;
  bool _error = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: ref.read(serverConfigProvider).baseUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).resetDemo();
      await ref.read(sessionProvider.notifier).set(null);
      ref.read(refreshTickProvider.notifier).bump();
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
          _message = e.message;
        });
      }
    }
  }

  Future<void> _toggle(bool on) async {
    await ref.read(serverConfigProvider.notifier).update(useServer: on, baseUrl: _url.text.trim());
    await ref.read(sessionProvider.notifier).set(null);
    ref.read(refreshTickProvider.notifier).bump();
    if (mounted) {
      setState(() {
        _error = false;
        _message = on ? 'Server mode is on. Sign in again.' : 'Server mode is off. Everything runs on this device.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(serverConfigProvider);
    final session = ref.watch(sessionProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Demo settings', style: Type.title()),
            const SizedBox(height: 4),
            Text('Hazelwick Pantry is a fictional cafe. Nothing here is real.', style: Type.caption(w: FontWeight.w400)),
            const SizedBox(height: 20),
            if (session != null) ...[
              OutlinedButton.icon(
                key: const Key('sign-out'),
                icon: const Icon(Icons.logout_rounded),
                label: Text('Sign out ${session.name}'),
                onPressed: () async {
                  await ref.read(sessionProvider.notifier).set(null);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              key: const Key('reset-demo'),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Reset demo data'),
              onPressed: _busy ? null : _reset,
            ),
            const SizedBox(height: 4),
            Text('Puts the sample members, stamps and specials back as they were.', style: Type.caption(w: FontWeight.w400)),
            const Divider(height: 32),
            SwitchListTile(
              key: const Key('use-server'),
              contentPadding: EdgeInsets.zero,
              title: Text('Use server', style: Type.label()),
              subtitle: Text('Off: no network calls are ever made.', style: Type.caption(w: FontWeight.w400)),
              value: cfg.useServer,
              onChanged: _toggle,
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('server-url'),
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Server address'),
              onSubmitted: (v) => ref.read(serverConfigProvider.notifier).update(baseUrl: v.trim()),
              onChanged: (v) => ref.read(serverConfigProvider.notifier).update(baseUrl: v.trim()),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              _error ? Notice.error(_message!) : Notice(_message!),
            ],
            const SizedBox(height: 16),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
          ],
        ),
      ),
    );
  }
}
