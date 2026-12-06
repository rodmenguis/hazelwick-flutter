import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/models.dart';
import 'state/providers.dart';
import 'ui/screens/card_screen.dart';
import 'ui/screens/owner_screen.dart';
import 'ui/screens/rewards_screen.dart';
import 'ui/screens/signin_screen.dart';
import 'ui/screens/special_detail_screen.dart';
import 'ui/screens/till_screen.dart';
import 'ui/screens/welcome_screen.dart';

String homeFor(Role role) => switch (role) {
      Role.customer => '/card',
      Role.staff => '/till',
      Role.owner => '/owner/numbers',
    };

/// Pure redirect rule (also unit tested). Returns null to stay put.
String? redirectFor({required Session? session, required Uri uri}) {
  final path = uri.path;
  final isPublic = path == '/' || path == '/signin' || path.startsWith('/special/');
  if (session == null) return isPublic ? null : '/';
  if (path == '/') return homeFor(session.role);
  if (path == '/signin') {
    final from = uri.queryParameters['from'];
    if (session.role == Role.customer && from != null && from.startsWith('/special/')) return from;
    return homeFor(session.role);
  }
  final allowed = switch (session.role) {
    Role.customer => path == '/card' || path == '/rewards' || path.startsWith('/special/'),
    Role.staff => path == '/till' || path.startsWith('/special/'),
    Role.owner => path == '/till' || path == '/owner/numbers' || path.startsWith('/special/'),
  };
  return allowed ? null : homeFor(session.role);
}

final routerProvider = Provider<GoRouter>((ref) {
  final tick = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => tick.value++);
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: tick,
    redirect: (context, state) => redirectFor(session: ref.read(sessionProvider), uri: state.uri),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/signin', builder: (_, _) => const SignInScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => CustomerShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/card', builder: (_, _) => const CardScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/rewards', builder: (_, _) => const RewardsScreen())]),
        ],
      ),
      GoRoute(path: '/special/:id', builder: (_, s) => SpecialDetailScreen(specialId: s.pathParameters['id']!)),
      GoRoute(path: '/till', builder: (_, _) => const TillScreen()),
      GoRoute(path: '/owner/numbers', builder: (_, _) => const OwnerNumbersScreen()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    tick.dispose();
  });
  return router;
});

/// Customer shell with the bottom tab bar (Card, Rewards).
class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.loyalty_outlined), selectedIcon: Icon(Icons.loyalty_rounded), label: 'Card'),
          NavigationDestination(icon: Icon(Icons.card_giftcard_outlined), selectedIcon: Icon(Icons.card_giftcard_rounded), label: 'Rewards'),
        ],
      ),
    );
  }
}
