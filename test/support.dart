import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hazelwick_pantry_rewards/app.dart';
import 'package:hazelwick_pantry_rewards/data/demo_store.dart';
import 'package:hazelwick_pantry_rewards/data/seed_loader.dart';
import 'package:hazelwick_pantry_rewards/domain/engine.dart';
import 'package:hazelwick_pantry_rewards/domain/models.dart';
import 'package:hazelwick_pantry_rewards/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The seed anchor, so timestamps are not shifted and tests are deterministic.
final DateTime kNow = DateTime.utc(2026, 12, 6, 18);

String seedText() => File('assets/seed.json').readAsStringSync();

DemoData freshData([DateTime? now]) => loadSeed(seedText(), now ?? kNow);

PantryEngine freshEngine({DateTime? now, DemoData? data}) {
  var t = now ?? kNow;
  return PantryEngine(data ?? freshData(t), now: () => t);
}

/// An engine whose clock the test can move.
({PantryEngine engine, void Function(Duration) advance, DemoData data}) steppedEngine() {
  var t = kNow;
  final data = freshData(t);
  return (engine: PantryEngine(data, now: () => t), advance: (d) => t = t.add(d), data: data);
}

const customerAva = Session(role: Role.customer, token: 'customer:mem_001', name: 'Ava Demo', memberId: 'mem_001');
const customerBen = Session(role: Role.customer, token: 'customer:mem_002', name: 'Ben Sample', memberId: 'mem_002');
const staffSam = Session(role: Role.staff, token: 'staff:stf_002', name: 'Sam Stamper', staffId: 'stf_002');
const ownerOlive = Session(role: Role.owner, token: 'owner:stf_001', name: 'Olive Owner', staffId: 'stf_001');

void setUpFonts() {
  GoogleFonts.config.allowRuntimeFetching = false;
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    if (msg.contains('google_fonts') || msg.contains('GoogleFonts') || msg.contains('Failed to load font')) return;
    original?.call(details);
  };
}

/// Pumps the whole app with an in-memory dataset. Optionally pre-signed-in.
Future<ProviderContainer> pumpApp(WidgetTester tester, {Session? session}) async {
  tester.view.physicalSize = const Size(1170, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({
    if (session != null) 'hp.session': jsonEncode(session.toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final store = await DemoStore.open(prefs, seed: () async => seedText(), clock: () => kNow);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      demoStoreProvider.overrideWithValue(store),
      clockProvider.overrideWithValue(() => kNow),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PantryApp()));
  await tester.pumpAndSettle();
  return container;
}
