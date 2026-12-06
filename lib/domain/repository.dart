import 'models.dart';

/// The only data surface the screens depend on. Two implementations:
/// LocalRepository (offline, default) and RemoteRepository (API.md).
abstract class Repository {
  /// Sets the signed-in session (or null when signed out).
  void attach(Session? session);

  // Public
  Future<Settings> getSettings();
  Future<List<SpecialDetail>> getActiveSpecials();
  Future<SpecialDetail> getSpecial(String id);
  Future<List<MemberSummary>> getDemoMembers();
  Future<Session> createSession(Role role, {String? memberId, String? staffId});
  Future<void> resetDemo();

  // Customer
  Future<Member> getMe();
  Future<Balance> getBalance();
  Future<List<ActivityItem>> getActivity({int limit = 5});
  Future<List<Code>> getCodes();
  Future<Set<String>> getClaimedSpecialIds();
  Future<Code> redeemReward();
  Future<Code> claimBirthday();
  Future<Code> claimSpecial(String specialId);

  // Staff
  Future<LookupResult> lookup(String code);
  Future<CreditResult> creditStamps(String memberCode, int qty, {String? confirmCode});
  Future<UndoResult> undoLastStamp(String memberCode, {required String confirmCode});
  Future<RedeemResult> redeemCode(String code);

  // Owner
  Future<OwnerNumbers> getOwnerNumbers();
}
