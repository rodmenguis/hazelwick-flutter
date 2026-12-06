import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/demo_store.dart';
import '../data/local_repository.dart';
import '../data/remote_repository.dart';
import '../domain/models.dart';
import '../domain/repository.dart';

/// Overridden in main() with the opened preferences.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('sharedPrefsProvider'));

/// Overridden in main() with the loaded local dataset.
final demoStoreProvider = Provider<DemoStore>((ref) => throw UnimplementedError('demoStoreProvider'));

/// Current time source (overridable in tests).
final clockProvider = Provider<DateTime Function()>((ref) => () => DateTime.now().toUtc());

// ---- "Use server" setting (off by default) ----

class ServerConfig {
  const ServerConfig({this.useServer = false, this.baseUrl = defaultBaseUrl});
  static const defaultBaseUrl = 'http://10.0.2.2:3000';
  final bool useServer;
  final String baseUrl;
}

class ServerConfigNotifier extends Notifier<ServerConfig> {
  static const _useKey = 'hp.useServer';
  static const _urlKey = 'hp.baseUrl';

  @override
  ServerConfig build() {
    final p = ref.read(sharedPrefsProvider);
    return ServerConfig(
      useServer: p.getBool(_useKey) ?? false,
      baseUrl: p.getString(_urlKey) ?? ServerConfig.defaultBaseUrl,
    );
  }

  Future<void> update({bool? useServer, String? baseUrl}) async {
    final p = ref.read(sharedPrefsProvider);
    final next = ServerConfig(useServer: useServer ?? state.useServer, baseUrl: baseUrl ?? state.baseUrl);
    await p.setBool(_useKey, next.useServer);
    await p.setString(_urlKey, next.baseUrl);
    state = next;
  }
}

final serverConfigProvider = NotifierProvider<ServerConfigNotifier, ServerConfig>(ServerConfigNotifier.new);

// ---- Session (persisted, no credentials) ----

class SessionNotifier extends Notifier<Session?> {
  static const _key = 'hp.session';

  @override
  Session? build() {
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return null;
    try {
      return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> set(Session? session) async {
    final p = ref.read(sharedPrefsProvider);
    if (session == null) {
      await p.remove(_key);
    } else {
      await p.setString(_key, jsonEncode(session.toJson()));
    }
    state = session;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, Session?>(SessionNotifier.new);

// ---- Repository: local by default, remote only when switched on ----

final repositoryProvider = Provider<Repository>((ref) {
  final cfg = ref.watch(serverConfigProvider);
  final session = ref.watch(sessionProvider);
  final Repository repo = cfg.useServer
      ? RemoteRepository(cfg.baseUrl)
      : LocalRepository(ref.watch(demoStoreProvider), now: ref.watch(clockProvider));
  repo.attach(session);
  return repo;
});

// ---- Data providers ----

/// Bumped after any mutation so every data provider reloads.
class RefreshTick extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final refreshTickProvider = NotifierProvider<RefreshTick, int>(RefreshTick.new);

Repository _repo(Ref ref) {
  ref.watch(refreshTickProvider);
  return ref.watch(repositoryProvider);
}

final settingsProvider = FutureProvider<Settings>((ref) => _repo(ref).getSettings());
final demoMembersProvider = FutureProvider<List<MemberSummary>>((ref) => _repo(ref).getDemoMembers());
final activeSpecialsProvider = FutureProvider<List<SpecialDetail>>((ref) => _repo(ref).getActiveSpecials());
final specialDetailProvider = FutureProvider.family<SpecialDetail, String>((ref, id) => _repo(ref).getSpecial(id));
final meProvider = FutureProvider<Member>((ref) => _repo(ref).getMe());
final balanceProvider = FutureProvider<Balance>((ref) => _repo(ref).getBalance());
final recentActivityProvider = FutureProvider<List<ActivityItem>>((ref) => _repo(ref).getActivity(limit: 5));
final historyProvider = FutureProvider<List<ActivityItem>>((ref) => _repo(ref).getActivity(limit: 100));
final codesProvider = FutureProvider<List<Code>>((ref) => _repo(ref).getCodes());
final claimsProvider = FutureProvider<Set<String>>((ref) => _repo(ref).getClaimedSpecialIds());
final ownerNumbersProvider = FutureProvider<OwnerNumbers>((ref) => _repo(ref).getOwnerNumbers());
