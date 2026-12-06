import 'package:flutter_test/flutter_test.dart';
import 'package:hazelwick_pantry_rewards/router.dart';
import 'package:hazelwick_pantry_rewards/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(setUpFonts);

  testWidgets('Welcome shows the seed headline and leads to the role picker', (tester) async {
    await pumpApp(tester);
    expect(find.text('Twelve stamps. One warm bun.'), findsOneWidget);
    expect(find.text('Join the club'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);

    await tester.tap(find.byKey(const Key('join')));
    await tester.pumpAndSettle();
    expect(find.text('Pick a role'), findsOneWidget);
    expect(find.text('Continue as staff'), findsOneWidget);
    expect(find.text('Continue as owner'), findsOneWidget);
    expect(find.text('Ava Demo'), findsOneWidget);
  });

  testWidgets('Card: Ava sees 7 of 12 and only active specials, and can claim one', (tester) async {
    final c = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('join')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('continue-customer')));
    await tester.pumpAndSettle();

    expect(c.read(sessionProvider)?.memberId, 'mem_001');
    expect(find.text('Hi, Ava'), findsOneWidget);
    expect(find.text('7 of 12'), findsOneWidget);
    expect(find.text('5 more stamps to unlock your treat.'), findsOneWidget);

    // Active specials only: not the ended, upcoming or withdrawn ones.
    expect(find.text('Two for Tuesday'), findsOneWidget);
    expect(find.text('Cookie happy hour'), findsOneWidget);
    expect(find.text('Free oat milk swap', skipOffstage: false), findsOneWidget);
    expect(find.text('Autumn spice latte'), findsNothing);
    expect(find.text('Weekend brunch box'), findsNothing);
    expect(find.text('Staff pick pie'), findsNothing);
    // Ava already claimed the oat milk swap.
    expect(find.byKey(const Key('view-spc_002'), skipOffstage: false), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('claim-spc_001')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('claim-spc_001')));
    await tester.pumpAndSettle();
    expect(find.text('Show this to the till.'), findsOneWidget);
    final shown = tester.widget<Text>(find.byKey(const Key('code-sheet-code'))).data!;
    expect(shown, startsWith('SP-'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('view-spc_001')), findsOneWidget);
  });

  testWidgets('Rewards: redeem is disabled below a full card', (tester) async {
    await pumpApp(tester, session: customerAva);
    await tester.tap(find.text('Rewards').last);
    await tester.pumpAndSettle();

    expect(find.text('Stamps now'), findsOneWidget);
    expect(find.text('Total earned'), findsOneWidget);
    expect(find.text('Rewards available'), findsOneWidget);
    final redeem = tester.widget<FilledButton>(find.byKey(const Key('redeem-reward')));
    expect(redeem.onPressed, isNull);
    expect(find.text('5 more stamps to unlock your treat.'), findsOneWidget);
    // Ava's birthday month is the current month and she has not had this year's treat.
    expect(find.byKey(const Key('birthday-treat')), findsOneWidget);
    await _scrollTo(tester, find.text('SP-N3R8WC'));
    expect(find.text('SP-N3R8WC'), findsOneWidget);
  });

  testWidgets('Rewards: a full card redeems into an RDM code and stamps drop', (tester) async {
    final c = await pumpApp(tester, session: customerBen);
    await tester.tap(find.text('Rewards').last);
    await tester.pumpAndSettle();

    final redeem = tester.widget<FilledButton>(find.byKey(const Key('redeem-reward')));
    expect(redeem.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('redeem-reward')));
    await tester.pumpAndSettle();
    final code = tester.widget<Text>(find.byKey(const Key('code-sheet-code'))).data!;
    expect(code, startsWith('RDM-'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(c.read(balanceProvider).value?.currentStamps, 0);
    expect(tester.widget<FilledButton>(find.byKey(const Key('redeem-reward'))).onPressed, isNull);
    expect(find.text('12 more stamps to unlock your treat.'), findsOneWidget);
  });

  testWidgets('Special detail: signed-out visitors see Join to claim', (tester) async {
    final c = await pumpApp(tester);
    final router = c.read(routerProvider);
    router.go('/special/spc_001');
    await tester.pumpAndSettle();
    expect(find.text('Two for Tuesday'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Join to claim'), findsOneWidget);
    expect(find.text('Claim'), findsNothing);
  });

  testWidgets('Special detail: ended special cannot be claimed', (tester) async {
    final c = await pumpApp(tester, session: customerAva);
    c.read(routerProvider).go('/special/spc_005');
    await tester.pumpAndSettle();
    expect(find.text('Autumn spice latte'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('claim-disabled'))).onPressed, isNull);
    expect(find.text('That special has ended.'), findsOneWidget);
  });

  testWidgets('Till: credit stamps, confirm the duplicate guard, redeem a code once', (tester) async {
    await pumpApp(tester, session: staffSam);
    expect(find.text('Next customer, please'), findsOneWidget);
    expect(find.text('Sam Stamper'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('till-code')), '204 227');
    await tester.tap(find.byKey(const Key('till-lookup')));
    await tester.pumpAndSettle();
    expect(find.text('Ava Demo'), findsOneWidget);
    expect(find.text('204 227'), findsOneWidget);
    expect(find.text('7 of 12'), findsOneWidget);

    await tester.tap(find.byKey(const Key('credit-stamp')));
    await tester.pumpAndSettle();
    expect(find.text('8 of 12'), findsOneWidget);

    // Crediting again within two minutes opens the confirm dialog.
    await tester.tap(find.byKey(const Key('credit-stamp')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm it is you'), findsOneWidget);
    expect(find.text('This member was stamped a moment ago. Enter your code to confirm.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('confirm-code')), 'HP-TEST');
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(find.text('9 of 12'), findsOneWidget);

    // Quantity stepper changes the button label.
    await tester.tap(find.byKey(const Key('qty-plus')));
    await tester.pump();
    expect(find.text('Credit 2 stamps'), findsOneWidget);

    // Redeem a code, then a second attempt is refused.
    await tester.tap(find.byKey(const Key('till-cancel')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('till-code')), 'rdm-h4t9zb');
    await tester.tap(find.byKey(const Key('till-lookup')));
    await tester.pumpAndSettle();
    expect(find.text('Free cinnamon bun'), findsOneWidget);
    expect(find.text('Nora Specimen'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mark-redeemed')));
    await tester.pumpAndSettle();
    expect(find.text('Redeemed'), findsOneWidget);

    await tester.tap(find.byKey(const Key('till-next-customer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('till-code')), 'RDM-H4T9ZB');
    await tester.tap(find.byKey(const Key('till-lookup')));
    await tester.pumpAndSettle();
    expect(find.text('That code has already been used.'), findsOneWidget);
    expect(find.byKey(const Key('mark-redeemed')), findsNothing);
  });

  testWidgets('Till: unknown code shows the friendly not found message', (tester) async {
    await pumpApp(tester, session: staffSam);
    await tester.enterText(find.byKey(const Key('till-code')), '000 000');
    await tester.tap(find.byKey(const Key('till-lookup')));
    await tester.pumpAndSettle();
    expect(find.text('We could not find that code.'), findsOneWidget);
  });

  testWidgets('Owner numbers: tiles come from local data, other tabs are skipped', (tester) async {
    final c = await pumpApp(tester, session: ownerOlive);
    final n = freshEngine().ownerNumbers();
    expect(c.read(ownerNumbersProvider).value?.members, n.members);
    expect(find.text('Members'), findsOneWidget);
    expect(find.text('${n.members}'), findsWidgets);
    expect(find.text('Skipped in demo'), findsNWidgets(5));
    expect(find.text('Open till'), findsOneWidget);
    expect(find.text('Rewards redeemed'), findsOneWidget);
    expect(find.text('Specials redeemed'), findsOneWidget);
  });

  testWidgets('Demo settings: reset restores seed data and signs out', (tester) async {
    final c = await pumpApp(tester, session: customerAva);
    await tester.tap(find.byTooltip('Demo settings'));
    await tester.pumpAndSettle();
    expect(find.text('Use server'), findsOneWidget);
    expect(c.read(serverConfigProvider).useServer, isFalse);
    await tester.tap(find.byKey(const Key('reset-demo')));
    await tester.pumpAndSettle();
    expect(c.read(sessionProvider), isNull);
    expect(find.text('Join the club'), findsOneWidget);
  });
}
