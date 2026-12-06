import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/engine.dart';
import 'seed_loader.dart';

typedef SeedSource = Future<String> Function();

/// Persists the local dataset in shared_preferences. First launch seeds from the
/// bundled seed.json, and [reset] restores it.
class DemoStore {
  DemoStore._(this._prefs, this._seed, this._clock, this.data);

  static const dataKey = 'hp.data.v1';

  final SharedPreferences _prefs;
  final SeedSource _seed;
  final DateTime Function() _clock;
  DemoData data;

  static Future<DemoStore> open(
    SharedPreferences prefs, {
    required SeedSource seed,
    DateTime Function()? clock,
  }) async {
    final now = clock ?? (() => DateTime.now().toUtc());
    final saved = prefs.getString(dataKey);
    if (saved != null) {
      try {
        final data = DemoData.fromJson(jsonDecode(saved) as Map<String, dynamic>);
        return DemoStore._(prefs, seed, now, data);
      } catch (_) {
        // Corrupt state: fall through and reseed.
      }
    }
    final data = loadSeed(await seed(), now());
    final store = DemoStore._(prefs, seed, now, data);
    await store.save();
    return store;
  }

  Future<void> save() => _prefs.setString(dataKey, jsonEncode(data.toJson()));

  /// Restores the bundled seed data, rebased to now.
  Future<void> reset() async {
    data = loadSeed(await _seed(), _clock());
    await save();
  }
}
