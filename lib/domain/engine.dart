import 'dart:math';

import 'models.dart';
import 'shop_time.dart';

/// The whole local dataset. Mutated in place by [PantryEngine].
class DemoData {
  DemoData({
    required this.settings,
    required this.staff,
    required this.members,
    required this.specials,
    required this.codes,
    required this.events,
  });

  Settings settings;
  final List<Staff> staff;
  final List<Member> members;
  final List<Special> specials;
  final List<Code> codes;
  final List<StampEvent> events;

  factory DemoData.fromJson(Map<String, dynamic> j) => DemoData(
        settings: Settings.fromJson(j['settings'] as Map<String, dynamic>),
        staff: [for (final e in j['staff'] as List) Staff.fromJson(e as Map<String, dynamic>)],
        members: [for (final e in j['members'] as List) Member.fromJson(e as Map<String, dynamic>)],
        specials: [for (final e in j['specials'] as List) Special.fromJson(e as Map<String, dynamic>)],
        codes: [for (final e in j['codes'] as List) Code.fromJson(e as Map<String, dynamic>)],
        events: [for (final e in j['stampEvents'] as List) StampEvent.fromJson(e as Map<String, dynamic>)],
      );

  Map<String, dynamic> toJson() => {
        'settings': settings.toJson(),
        'staff': [for (final e in staff) e.toJson()],
        'members': [for (final e in members) e.toJson()],
        'specials': [for (final e in specials) e.toJson()],
        'codes': [for (final e in codes) e.toJson()],
        'stampEvents': [for (final e in events) e.toJson()],
      };
}

const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// True when the member may claim a birthday treat now (SPEC 4.7 month and year check only).
bool isBirthdayEligible(Member member, List<Code> memberCodes, DateTime now) {
  final month = member.birthdayThisMonth ? ShopTime.monthOf(now) : member.birthMonth;
  if (month != ShopTime.monthOf(now)) return false;
  final year = ShopTime.yearOf(now);
  return !memberCodes.any((c) => c.kind == CodeKind.birthday && ShopTime.yearOf(c.createdAt) == year);
}

/// Pure business rules from SPEC.md section 4, working on [DemoData].
class PantryEngine {
  PantryEngine(this.data, {DateTime Function()? now, Random? random})
      : _now = now ?? (() => DateTime.now().toUtc()),
        _random = random ?? Random.secure();

  final DemoData data;
  final DateTime Function() _now;
  final Random _random;

  DateTime get now => _now().toUtc();
  Settings get settings => data.settings;

  // ---- lookups ----

  Member memberById(String id) {
    final m = data.members.where((m) => m.id == id && m.deletedAt == null);
    if (m.isEmpty) throw AppException.token('NOT_FOUND');
    return m.first;
  }

  Member? _memberByCode(String digits) {
    for (final m in data.members) {
      if (m.memberCode == digits && m.deletedAt == null) return m;
    }
    return null;
  }

  Staff staffById(String id) {
    final s = data.staff.where((s) => s.id == id);
    if (s.isEmpty) throw AppException.token('UNAUTHORIZED');
    return s.first;
  }

  // ---- balances ----

  Balance balanceFor(String memberId) {
    var current = 0;
    var stamps = 0;
    var undos = 0;
    for (final e in data.events) {
      if (e.memberId != memberId) continue;
      current += e.delta;
      if (e.kind == EventKind.stamp) stamps++;
      if (e.kind == EventKind.undo) undos++;
    }
    final per = settings.stampsPerCard;
    return Balance(
      currentStamps: current,
      totalEarned: stamps - undos,
      rewardsAvailable: current <= 0 ? 0 : current ~/ per,
    );
  }

  List<ActivityItem> activity(String memberId, {int limit = 5}) {
    final items = <ActivityItem>[];
    for (final e in data.events) {
      if (e.memberId != memberId) continue;
      switch (e.kind) {
        case EventKind.stamp:
          items.add(ActivityItem(id: e.id, kind: ActivityKind.stamp, title: 'Stamp added', at: e.createdAt, delta: 1));
        case EventKind.undo:
          items.add(ActivityItem(id: e.id, kind: ActivityKind.undo, title: 'Stamp removed', at: e.createdAt, delta: -1));
        case EventKind.rewardDebit:
          items.add(ActivityItem(
              id: e.id,
              kind: ActivityKind.reward,
              title: 'Reward redeemed: ${settings.rewardName}',
              at: e.createdAt));
      }
    }
    for (final c in data.codes) {
      if (c.memberId != memberId) continue;
      if (c.kind == CodeKind.special) {
        final title = data.specials.where((s) => s.id == c.specialId).map((s) => s.title).firstOrNull ?? 'Special';
        items.add(ActivityItem(id: c.id, kind: ActivityKind.special, title: 'Special claimed: $title', at: c.createdAt));
      } else if (c.kind == CodeKind.birthday) {
        items.add(ActivityItem(id: c.id, kind: ActivityKind.birthday, title: 'Birthday treat', at: c.createdAt));
      }
    }
    items.sort((a, b) => b.at.compareTo(a.at));
    final cap = limit.clamp(1, 100);
    return items.take(cap).toList();
  }

  List<Code> codesFor(String memberId) {
    final list = data.codes.where((c) => c.memberId == memberId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Set<String> claimedSpecialIds(String memberId) => {
        for (final c in data.codes)
          if (c.memberId == memberId && c.kind == CodeKind.special && c.specialId != null) c.specialId!,
      };

  // ---- specials ----

  SpecialStatus specialStatus(Special s) {
    final t = now;
    if (!s.active) return SpecialStatus.withdrawn;
    if (s.endsAt != null && !t.isBefore(s.endsAt!)) return SpecialStatus.ended;
    if (s.startsAt != null && t.isBefore(s.startsAt!)) return SpecialStatus.upcoming;
    return SpecialStatus.active;
  }

  /// Active specials sorted by end time ascending, nulls last.
  List<Special> activeSpecials() {
    final list = data.specials.where((s) => specialStatus(s) == SpecialStatus.active).toList();
    list.sort((a, b) {
      if (a.endsAt == null && b.endsAt == null) return 0;
      if (a.endsAt == null) return 1;
      if (b.endsAt == null) return -1;
      return a.endsAt!.compareTo(b.endsAt!);
    });
    return list;
  }

  SpecialDetail specialDetail(String id) {
    final s = data.specials.where((s) => s.id == id);
    if (s.isEmpty) throw AppException.token('NOT_FOUND');
    return SpecialDetail(special: s.first, status: specialStatus(s.first));
  }

  // ---- codes ----

  String _newCode(String prefix) {
    while (true) {
      final body = List.generate(6, (_) => _codeAlphabet[_random.nextInt(_codeAlphabet.length)]).join();
      final code = '$prefix$body';
      if (!data.codes.any((c) => c.code == code)) return code;
    }
  }

  String _nextId(String prefix, Iterable<String> existing) {
    var max = 0;
    for (final id in existing) {
      final n = int.tryParse(id.substring(prefix.length)) ?? 0;
      if (n > max) max = n;
    }
    return '$prefix${(max + 1).toString().padLeft(3, '0')}';
  }

  Code _createCode(CodeKind kind, String memberId, {String? specialId}) {
    final prefix = switch (kind) {
      CodeKind.reward => 'RDM-',
      CodeKind.birthday => 'BD-',
      CodeKind.special => 'SP-',
    };
    final code = Code(
      id: _nextId('cod_', data.codes.map((c) => c.id)),
      code: _newCode(prefix),
      kind: kind,
      memberId: memberId,
      specialId: specialId,
      createdAt: now,
    );
    data.codes.add(code);
    return code;
  }

  // ---- customer actions ----

  Code redeemReward(String memberId) {
    memberById(memberId);
    final per = settings.stampsPerCard;
    if (balanceFor(memberId).currentStamps < per) throw AppException.token('NOT_ENOUGH_STAMPS');
    data.events.add(StampEvent(
      id: _nextId('evt_', data.events.map((e) => e.id)),
      memberId: memberId,
      kind: EventKind.rewardDebit,
      delta: -per,
      createdAt: now,
    ));
    return _createCode(CodeKind.reward, memberId);
  }

  Code claimBirthday(String memberId) {
    final member = memberById(memberId);
    final mine = codesFor(memberId);
    final month = member.birthdayThisMonth ? ShopTime.monthOf(now) : member.birthMonth;
    if (month != ShopTime.monthOf(now)) throw AppException.token('NOT_BIRTHDAY_MONTH');
    if (!isBirthdayEligible(member, mine, now)) throw AppException.token('ALREADY_CLAIMED_THIS_YEAR');
    return _createCode(CodeKind.birthday, memberId);
  }

  Code claimSpecial(String memberId, String specialId) {
    memberById(memberId);
    final detail = specialDetail(specialId);
    if (detail.status != SpecialStatus.active) throw AppException.token('SPECIAL_NOT_ACTIVE');
    if (claimedSpecialIds(memberId).contains(specialId)) throw AppException.token('ALREADY_CLAIMED');
    return _createCode(CodeKind.special, memberId, specialId: specialId);
  }

  // ---- staff actions ----

  static String normalizeLookup(String input) => input.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  /// Returns the canonical one-time code (with hyphen) or null if [normalized] is not code shaped.
  static String? _asOneTimeCode(String normalized) {
    final m = RegExp(r'^(RDM|BD|SP)-?([A-Z0-9]{6})$').firstMatch(normalized);
    return m == null ? null : '${m.group(1)}-${m.group(2)}';
  }

  Code? _codeByText(String normalized) {
    final canon = _asOneTimeCode(normalized);
    if (canon == null) return null;
    for (final c in data.codes) {
      if (c.code == canon) return c;
    }
    return null;
  }

  String _labelFor(Code c) => switch (c.kind) {
        CodeKind.reward => settings.rewardName,
        CodeKind.birthday => 'Birthday treat',
        CodeKind.special => data.specials.where((s) => s.id == c.specialId).map((s) => s.title).firstOrNull ?? 'Special',
      };

  LookupResult lookup(String input) {
    final n = normalizeLookup(input);
    if (n.isEmpty) throw AppException.token('INVALID_INPUT');
    if (_asOneTimeCode(n) != null) {
      final c = _codeByText(n);
      if (c == null) throw AppException.token('NOT_FOUND');
      return CodeLookup(
        code: c,
        label: _labelFor(c),
        memberName: memberById(c.memberId).fullName,
        redeemed: c.redeemed,
      );
    }
    final digits = n.replaceAll('-', '');
    final m = RegExp(r'^\d{6}$').hasMatch(digits) ? _memberByCode(digits) : null;
    if (m == null) throw AppException.token('NOT_FOUND');
    final bal = balanceFor(m.id);
    final per = settings.stampsPerCard;
    final into = bal.currentStamps <= 0 ? 0 : bal.currentStamps % per;
    return MemberLookup(
      member: m.summary,
      balance: bal,
      stampsPerCard: per,
      maxStampsPerOrder: settings.maxStampsPerOrder,
      toNextTreat: bal.currentStamps >= per ? 0 : per - into,
    );
  }

  Staff _activeStaff(String staffId) {
    final s = staffById(staffId);
    if (!s.active) throw AppException.token('UNAUTHORIZED');
    return s;
  }

  CreditResult creditStamps(String staffId, String memberCode, int qty, {String? confirmCode}) {
    _activeStaff(staffId);
    final member = _memberByCode(normalizeLookup(memberCode).replaceAll('-', ''));
    if (member == null) throw AppException.token('NOT_FOUND');
    if (qty < 1 || qty > settings.maxStampsPerOrder) throw AppException.token('INVALID_INPUT');
    final t = now;
    final recent = data.events.any((e) =>
        e.memberId == member.id &&
        e.staffId == staffId &&
        e.kind == EventKind.stamp &&
        t.difference(e.createdAt) < const Duration(minutes: 2));
    if (recent && (confirmCode == null || confirmCode.trim().isEmpty)) {
      throw AppException.token('CONFIRM_REQUIRED');
    }
    final ids = <String>[];
    for (var i = 0; i < qty; i++) {
      final id = _nextId('evt_', data.events.map((e) => e.id));
      data.events.add(StampEvent(id: id, memberId: member.id, staffId: staffId, kind: EventKind.stamp, delta: 1, createdAt: t));
      ids.add(id);
    }
    return CreditResult(balance: balanceFor(member.id), eventIds: ids, member: member.summary);
  }

  UndoResult undoLastStamp(String staffId, String memberCode, {String? confirmCode}) {
    _activeStaff(staffId);
    final member = _memberByCode(normalizeLookup(memberCode).replaceAll('-', ''));
    if (member == null) throw AppException.token('NOT_FOUND');
    final t = now;
    final undone = {for (final e in data.events) if (e.undoesEventId != null) e.undoesEventId!};
    final stamps = data.events
        .where((e) => e.memberId == member.id && e.kind == EventKind.stamp)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final latest = stamps.firstOrNull;
    if (latest == null ||
        undone.contains(latest.id) ||
        t.difference(latest.createdAt) >= const Duration(minutes: 10) ||
        balanceFor(member.id).currentStamps < 1) {
      throw AppException.token('NOTHING_TO_UNDO');
    }
    if (confirmCode == null || confirmCode.trim().isEmpty) throw AppException.token('CONFIRM_REQUIRED');
    final id = _nextId('evt_', data.events.map((e) => e.id));
    data.events.add(StampEvent(
        id: id,
        memberId: member.id,
        staffId: staffId,
        kind: EventKind.undo,
        delta: -1,
        createdAt: t,
        undoesEventId: latest.id));
    return UndoResult(balance: balanceFor(member.id), undoneEventId: latest.id);
  }

  RedeemResult redeemCode(String staffId, String input) {
    _activeStaff(staffId);
    final c = _codeByText(normalizeLookup(input));
    if (c == null) throw AppException.token('NOT_FOUND');
    if (c.redeemed) throw AppException.token('ALREADY_REDEEMED');
    if (c.kind == CodeKind.special) {
      final status = specialStatus(data.specials.firstWhere((s) => s.id == c.specialId));
      if (status == SpecialStatus.ended || status == SpecialStatus.withdrawn) {
        throw AppException.token('SPECIAL_ENDED');
      }
    }
    final updated = c.copyWith(redeemedAt: now, redeemedByStaffId: staffId);
    data.codes[data.codes.indexWhere((x) => x.id == c.id)] = updated;
    return RedeemResult(code: updated, label: _labelFor(updated), memberName: memberById(c.memberId).fullName);
  }

  // ---- owner ----

  OwnerNumbers ownerNumbers() {
    final t = now;
    final today = ShopTime.startOfShopDay(t);
    final d7 = t.subtract(const Duration(days: 7));
    final d30 = t.subtract(const Duration(days: 30));
    int net(DateTime since) {
      var n = 0;
      for (final e in data.events) {
        if (e.createdAt.isBefore(since)) continue;
        if (e.kind == EventKind.stamp) n++;
        if (e.kind == EventKind.undo) n--;
      }
      return n;
    }

    final active = <String>{
      for (final e in data.events)
        if (e.kind == EventKind.stamp && !e.createdAt.isBefore(d30)) e.memberId,
    };
    int redeemed(CodeKind k) => data.codes.where((c) => c.kind == k && c.redeemed).length;
    final live = data.members.where((m) => m.deletedAt == null);
    return OwnerNumbers(
      members: live.length,
      newThisWeek: live.where((m) => !m.createdAt.isBefore(d7)).length,
      active30d: active.length,
      stampsToday: net(today),
      stamps7d: net(d7),
      stamps30d: net(d30),
      rewardsRedeemed: redeemed(CodeKind.reward),
      birthdaysRedeemed: redeemed(CodeKind.birthday),
      specialsRedeemed: redeemed(CodeKind.special),
    );
  }
}
