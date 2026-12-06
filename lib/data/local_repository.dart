import '../domain/engine.dart';
import '../domain/models.dart';
import '../domain/repository.dart';
import 'demo_store.dart';

/// Fully offline repository: rules from [PantryEngine] over data in [DemoStore].
/// Never touches the network.
class LocalRepository implements Repository {
  LocalRepository(this.store, {this._now});

  final DemoStore store;
  final DateTime Function()? _now;
  Session? _session;

  PantryEngine get _engine => PantryEngine(store.data, now: _now);

  @override
  void attach(Session? session) => _session = session;

  String get _memberId {
    final s = _session;
    if (s == null) throw AppException.token('UNAUTHORIZED');
    if (s.role != Role.customer || s.memberId == null) throw AppException.token('FORBIDDEN');
    return s.memberId!;
  }

  String get _staffId {
    final s = _session;
    if (s == null) throw AppException.token('UNAUTHORIZED');
    if (s.role == Role.customer || s.staffId == null) throw AppException.token('FORBIDDEN');
    return s.staffId!;
  }

  void _requireOwner() {
    final s = _session;
    if (s == null) throw AppException.token('UNAUTHORIZED');
    if (s.role != Role.owner) throw AppException.token('FORBIDDEN');
  }

  @override
  Future<Settings> getSettings() async => store.data.settings;

  @override
  Future<List<SpecialDetail>> getActiveSpecials() async {
    final e = _engine;
    return [for (final s in e.activeSpecials()) e.specialDetail(s.id)];
  }

  @override
  Future<SpecialDetail> getSpecial(String id) async => _engine.specialDetail(id);

  @override
  Future<List<MemberSummary>> getDemoMembers() async =>
      [for (final m in store.data.members) if (m.deletedAt == null) m.summary];

  @override
  Future<Session> createSession(Role role, {String? memberId, String? staffId}) async {
    final e = _engine;
    switch (role) {
      case Role.customer:
        if (memberId == null) throw AppException.token('INVALID_INPUT');
        final m = e.memberById(memberId);
        return Session(role: role, token: 'customer:${m.id}', name: m.fullName, memberId: m.id);
      case Role.staff:
      case Role.owner:
        final id = staffId ?? (role == Role.owner ? 'stf_001' : 'stf_002');
        final s = e.staffById(id);
        if (!s.active || s.role != role.name) throw AppException.token('FORBIDDEN');
        return Session(role: role, token: '${role.name}:${s.id}', name: s.fullName, staffId: s.id);
    }
  }

  @override
  Future<void> resetDemo() => store.reset();

  @override
  Future<Member> getMe() async => _engine.memberById(_memberId);

  @override
  Future<Balance> getBalance() async => _engine.balanceFor(_engine.memberById(_memberId).id);

  @override
  Future<List<ActivityItem>> getActivity({int limit = 5}) async => _engine.activity(_memberId, limit: limit);

  @override
  Future<List<Code>> getCodes() async => _engine.codesFor(_memberId);

  @override
  Future<Set<String>> getClaimedSpecialIds() async => _engine.claimedSpecialIds(_memberId);

  Future<T> _mutate<T>(T Function(PantryEngine e) action) async {
    final result = action(_engine);
    await store.save();
    return result;
  }

  @override
  Future<Code> redeemReward() => _mutate((e) => e.redeemReward(_memberId));

  @override
  Future<Code> claimBirthday() => _mutate((e) => e.claimBirthday(_memberId));

  @override
  Future<Code> claimSpecial(String specialId) => _mutate((e) => e.claimSpecial(_memberId, specialId));

  @override
  Future<LookupResult> lookup(String code) async {
    _staffId;
    return _engine.lookup(code);
  }

  @override
  Future<CreditResult> creditStamps(String memberCode, int qty, {String? confirmCode}) =>
      _mutate((e) => e.creditStamps(_staffId, memberCode, qty, confirmCode: confirmCode));

  @override
  Future<UndoResult> undoLastStamp(String memberCode, {required String confirmCode}) =>
      _mutate((e) => e.undoLastStamp(_staffId, memberCode, confirmCode: confirmCode));

  @override
  Future<RedeemResult> redeemCode(String code) => _mutate((e) => e.redeemCode(_staffId, code));

  @override
  Future<OwnerNumbers> getOwnerNumbers() async {
    _requireOwner();
    return _engine.ownerNumbers();
  }
}
