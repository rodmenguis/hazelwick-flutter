/// Plain data models. JSON is camelCase, matching API.md and seed.json.
library;

enum Role { customer, staff, owner }

enum CodeKind { reward, birthday, special }

enum EventKind { stamp, undo, rewardDebit }

enum SpecialStatus { active, upcoming, ended, withdrawn }

enum ActivityKind { stamp, undo, reward, special, birthday }

DateTime? _dt(Object? v) => v == null ? null : DateTime.parse(v as String).toUtc();
String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

/// Error with a stable token and a friendly message (SPEC.md 4.8).
class AppException implements Exception {
  const AppException(this.token, this.message);
  final String token;
  final String message;

  static const Map<String, String> messages = {
    'NOT_ENOUGH_STAMPS': 'You need a full card to redeem.',
    'NOT_BIRTHDAY_MONTH': 'Your birthday treat is only available in your birthday month.',
    'ALREADY_CLAIMED_THIS_YEAR': "You have already had this year's birthday treat.",
    'SPECIAL_NOT_ACTIVE': 'This special is not running right now.',
    'ALREADY_CLAIMED': 'You have already claimed this special.',
    'NOT_FOUND': 'We could not find that code.',
    'CONFIRM_REQUIRED': 'This member was stamped a moment ago. Enter your code to confirm.',
    'NOTHING_TO_UNDO': 'There is no recent stamp to undo.',
    'ALREADY_REDEEMED': 'That code has already been used.',
    'SPECIAL_ENDED': 'That special has ended.',
    'RATE_LIMITED': 'Slow down a little and try again.',
    'LOCKED': 'Too many wrong codes. Try again in 15 minutes.',
    'UNAUTHORIZED': 'Please sign in again.',
    'FORBIDDEN': 'That is not available for your role.',
    'INVALID_INPUT': 'That does not look right. Check it and try again.',
    'NETWORK': 'We could not reach the server. Check the address or switch it off.',
  };

  factory AppException.token(String token) =>
      AppException(token, messages[token] ?? 'Something went wrong. Try again.');

  @override
  String toString() => '$token: $message';
}

class Settings {
  const Settings({
    required this.stampsPerCard,
    required this.maxStampsPerOrder,
    required this.rewardName,
    required this.rewardDescription,
    required this.welcomeHeadline,
  });

  final int stampsPerCard;
  final int maxStampsPerOrder;
  final String rewardName;
  final String rewardDescription;
  final String welcomeHeadline;

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        stampsPerCard: (j['stampsPerCard'] as num).toInt(),
        maxStampsPerOrder: (j['maxStampsPerOrder'] as num).toInt(),
        rewardName: j['rewardName'] as String,
        rewardDescription: j['rewardDescription'] as String,
        welcomeHeadline: j['welcomeHeadline'] as String,
      );

  Map<String, dynamic> toJson() => {
        'stampsPerCard': stampsPerCard,
        'maxStampsPerOrder': maxStampsPerOrder,
        'rewardName': rewardName,
        'rewardDescription': rewardDescription,
        'welcomeHeadline': welcomeHeadline,
      };
}

class Member {
  const Member({
    required this.id,
    required this.fullName,
    required this.dateOfBirth,
    required this.email,
    required this.phone,
    required this.memberCode,
    required this.createdAt,
    required this.emailOptIn,
    this.deletedAt,
    this.birthdayThisMonth = false,
  });

  final String id;
  final String fullName;
  final String dateOfBirth; // YYYY-MM-DD
  final String email;
  final String phone;
  final String memberCode;
  final DateTime createdAt;
  final bool emailOptIn;
  final DateTime? deletedAt;
  final bool birthdayThisMonth;

  String get firstName => fullName.split(' ').first;

  /// Month (1 to 12) of the date of birth.
  int get birthMonth => int.parse(dateOfBirth.substring(5, 7));

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: j['id'] as String,
        fullName: j['fullName'] as String,
        dateOfBirth: j['dateOfBirth'] as String,
        email: (j['email'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        memberCode: j['memberCode'] as String,
        createdAt: _dt(j['createdAt'])!,
        emailOptIn: (j['emailOptIn'] as bool?) ?? false,
        deletedAt: _dt(j['deletedAt']),
        birthdayThisMonth: (j['birthdayThisMonth'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'dateOfBirth': dateOfBirth,
        'email': email,
        'phone': phone,
        'memberCode': memberCode,
        'createdAt': _iso(createdAt),
        'emailOptIn': emailOptIn,
        'deletedAt': _iso(deletedAt),
        'birthdayThisMonth': birthdayThisMonth,
      };

  MemberSummary get summary => MemberSummary(id: id, fullName: fullName, memberCode: memberCode);
}

class MemberSummary {
  const MemberSummary({required this.id, required this.fullName, required this.memberCode});
  final String id;
  final String fullName;
  final String memberCode;

  factory MemberSummary.fromJson(Map<String, dynamic> j) => MemberSummary(
        id: j['id'] as String,
        fullName: j['fullName'] as String,
        memberCode: j['memberCode'] as String,
      );
}

class Staff {
  const Staff({
    required this.id,
    required this.fullName,
    required this.workEmail,
    required this.role,
    required this.active,
    required this.createdAt,
    this.revokedAt,
  });

  final String id;
  final String fullName;
  final String workEmail;
  final String role; // staff | owner
  final bool active;
  final DateTime createdAt;
  final DateTime? revokedAt;

  factory Staff.fromJson(Map<String, dynamic> j) => Staff(
        id: j['id'] as String,
        fullName: j['fullName'] as String,
        workEmail: (j['workEmail'] as String?) ?? '',
        role: j['role'] as String,
        active: j['active'] as bool,
        createdAt: _dt(j['createdAt'])!,
        revokedAt: _dt(j['revokedAt']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'workEmail': workEmail,
        'role': role,
        'active': active,
        'createdAt': _iso(createdAt),
        'revokedAt': _iso(revokedAt),
      };
}

class StampEvent {
  const StampEvent({
    required this.id,
    required this.memberId,
    required this.kind,
    required this.delta,
    required this.createdAt,
    this.staffId,
    this.undoesEventId,
  });

  final String id;
  final String memberId;
  final String? staffId;
  final EventKind kind;
  final int delta;
  final DateTime createdAt;
  final String? undoesEventId;

  static EventKind kindFrom(String s) => switch (s) {
        'stamp' => EventKind.stamp,
        'undo' => EventKind.undo,
        'reward_debit' => EventKind.rewardDebit,
        _ => throw FormatException('Unknown event kind $s'),
      };

  static String kindTo(EventKind k) => switch (k) {
        EventKind.stamp => 'stamp',
        EventKind.undo => 'undo',
        EventKind.rewardDebit => 'reward_debit',
      };

  factory StampEvent.fromJson(Map<String, dynamic> j) => StampEvent(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        staffId: j['staffId'] as String?,
        kind: kindFrom(j['kind'] as String),
        delta: (j['delta'] as num).toInt(),
        createdAt: _dt(j['createdAt'])!,
        undoesEventId: j['undoesEventId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'memberId': memberId,
        'staffId': staffId,
        'kind': kindTo(kind),
        'delta': delta,
        'createdAt': _iso(createdAt),
        'undoesEventId': undoesEventId,
      };
}

class Special {
  const Special({
    required this.id,
    required this.title,
    required this.description,
    required this.active,
    required this.createdAt,
    this.imagePath,
    this.startsAt,
    this.endsAt,
  });

  final String id;
  final String title;
  final String description;
  final String? imagePath;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool active;
  final DateTime createdAt;

  factory Special.fromJson(Map<String, dynamic> j) => Special(
        id: j['id'] as String,
        title: j['title'] as String,
        description: (j['description'] as String?) ?? '',
        imagePath: j['imagePath'] as String?,
        startsAt: _dt(j['startsAt']),
        endsAt: _dt(j['endsAt']),
        active: (j['active'] as bool?) ?? true,
        createdAt: _dt(j['createdAt']) ?? DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'imagePath': imagePath,
        'startsAt': _iso(startsAt),
        'endsAt': _iso(endsAt),
        'active': active,
        'createdAt': _iso(createdAt),
      };
}

class SpecialDetail {
  const SpecialDetail({required this.special, required this.status});
  final Special special;
  final SpecialStatus status;

  factory SpecialDetail.fromJson(Map<String, dynamic> j) => SpecialDetail(
        special: Special.fromJson(j),
        status: switch (j['status']) {
          'upcoming' => SpecialStatus.upcoming,
          'ended' => SpecialStatus.ended,
          'withdrawn' => SpecialStatus.withdrawn,
          _ => SpecialStatus.active,
        },
      );
}

class Code {
  const Code({
    required this.id,
    required this.code,
    required this.kind,
    required this.memberId,
    required this.createdAt,
    this.specialId,
    this.redeemedAt,
    this.redeemedByStaffId,
  });

  final String id;
  final String code;
  final CodeKind kind;
  final String memberId;
  final String? specialId;
  final DateTime createdAt;
  final DateTime? redeemedAt;
  final String? redeemedByStaffId;

  bool get redeemed => redeemedAt != null;

  Code copyWith({DateTime? redeemedAt, String? redeemedByStaffId}) => Code(
        id: id,
        code: code,
        kind: kind,
        memberId: memberId,
        specialId: specialId,
        createdAt: createdAt,
        redeemedAt: redeemedAt ?? this.redeemedAt,
        redeemedByStaffId: redeemedByStaffId ?? this.redeemedByStaffId,
      );

  factory Code.fromJson(Map<String, dynamic> j) => Code(
        id: j['id'] as String,
        code: j['code'] as String,
        kind: CodeKind.values.byName(j['kind'] as String),
        memberId: j['memberId'] as String,
        specialId: j['specialId'] as String?,
        createdAt: _dt(j['createdAt'])!,
        redeemedAt: _dt(j['redeemedAt']),
        redeemedByStaffId: j['redeemedByStaffId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'kind': kind.name,
        'memberId': memberId,
        'specialId': specialId,
        'createdAt': _iso(createdAt),
        'redeemedAt': _iso(redeemedAt),
        'redeemedByStaffId': redeemedByStaffId,
      };
}

class Balance {
  const Balance({required this.currentStamps, required this.totalEarned, required this.rewardsAvailable});
  final int currentStamps;
  final int totalEarned;
  final int rewardsAvailable;

  factory Balance.fromJson(Map<String, dynamic> j) => Balance(
        currentStamps: (j['currentStamps'] as num).toInt(),
        totalEarned: (j['totalEarned'] as num).toInt(),
        rewardsAvailable: (j['rewardsAvailable'] as num).toInt(),
      );
}

class ActivityItem {
  const ActivityItem({required this.id, required this.kind, required this.title, required this.at, this.delta});
  final String id;
  final ActivityKind kind;
  final String title;
  final DateTime at;
  final int? delta;

  factory ActivityItem.fromJson(Map<String, dynamic> j) => ActivityItem(
        id: j['id'] as String,
        kind: ActivityKind.values.byName(j['kind'] as String),
        title: j['title'] as String,
        at: _dt(j['at'])!,
        delta: (j['delta'] as num?)?.toInt(),
      );
}

/// Result of a till lookup: either a member or a one-time code.
sealed class LookupResult {
  const LookupResult();
  factory LookupResult.fromJson(Map<String, dynamic> j) {
    if (j['type'] == 'member') {
      return MemberLookup(
        member: MemberSummary.fromJson(j['member'] as Map<String, dynamic>),
        balance: Balance.fromJson(j['balance'] as Map<String, dynamic>),
        stampsPerCard: (j['stampsPerCard'] as num).toInt(),
        maxStampsPerOrder: (j['maxStampsPerOrder'] as num).toInt(),
        toNextTreat: (j['toNextTreat'] as num).toInt(),
      );
    }
    return CodeLookup(
      code: Code.fromJson(j['code'] as Map<String, dynamic>),
      label: j['label'] as String,
      memberName: j['memberName'] as String,
      redeemed: j['redeemed'] as bool,
    );
  }
}

class MemberLookup extends LookupResult {
  const MemberLookup({
    required this.member,
    required this.balance,
    required this.stampsPerCard,
    required this.maxStampsPerOrder,
    required this.toNextTreat,
  });
  final MemberSummary member;
  final Balance balance;
  final int stampsPerCard;
  final int maxStampsPerOrder;
  final int toNextTreat;
}

class CodeLookup extends LookupResult {
  const CodeLookup({required this.code, required this.label, required this.memberName, required this.redeemed});
  final Code code;
  final String label;
  final String memberName;
  final bool redeemed;
}

class RedeemResult {
  const RedeemResult({required this.code, required this.label, required this.memberName});
  final Code code;
  final String label;
  final String memberName;

  factory RedeemResult.fromJson(Map<String, dynamic> j) => RedeemResult(
        code: Code.fromJson(j['code'] as Map<String, dynamic>),
        label: j['label'] as String,
        memberName: j['memberName'] as String,
      );
}

class CreditResult {
  const CreditResult({required this.balance, required this.eventIds, required this.member});
  final Balance balance;
  final List<String> eventIds;
  final MemberSummary member;

  factory CreditResult.fromJson(Map<String, dynamic> j) => CreditResult(
        balance: Balance.fromJson(j['balance'] as Map<String, dynamic>),
        eventIds: (j['eventIds'] as List).cast<String>(),
        member: MemberSummary.fromJson(j['member'] as Map<String, dynamic>),
      );
}

class UndoResult {
  const UndoResult({required this.balance, required this.undoneEventId});
  final Balance balance;
  final String undoneEventId;

  factory UndoResult.fromJson(Map<String, dynamic> j) => UndoResult(
        balance: Balance.fromJson(j['balance'] as Map<String, dynamic>),
        undoneEventId: j['undoneEventId'] as String,
      );
}

class OwnerNumbers {
  const OwnerNumbers({
    required this.members,
    required this.newThisWeek,
    required this.active30d,
    required this.stampsToday,
    required this.stamps7d,
    required this.stamps30d,
    required this.rewardsRedeemed,
    required this.birthdaysRedeemed,
    required this.specialsRedeemed,
  });
  final int members;
  final int newThisWeek;
  final int active30d;
  final int stampsToday;
  final int stamps7d;
  final int stamps30d;
  final int rewardsRedeemed;
  final int birthdaysRedeemed;
  final int specialsRedeemed;

  factory OwnerNumbers.fromJson(Map<String, dynamic> j) => OwnerNumbers(
        members: (j['members'] as num).toInt(),
        newThisWeek: (j['newThisWeek'] as num).toInt(),
        active30d: (j['active30d'] as num).toInt(),
        stampsToday: (j['stampsToday'] as num).toInt(),
        stamps7d: (j['stamps7d'] as num).toInt(),
        stamps30d: (j['stamps30d'] as num).toInt(),
        rewardsRedeemed: (j['rewardsRedeemed'] as num).toInt(),
        birthdaysRedeemed: (j['birthdaysRedeemed'] as num).toInt(),
        specialsRedeemed: (j['specialsRedeemed'] as num).toInt(),
      );
}

/// Demo session. For local mode the token is just "role:id".
class Session {
  const Session({required this.role, required this.token, required this.name, this.memberId, this.staffId});
  final Role role;
  final String token;
  final String name;
  final String? memberId;
  final String? staffId;

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        role: Role.values.byName(j['role'] as String),
        token: j['token'] as String,
        name: j['name'] as String,
        memberId: j['memberId'] as String?,
        staffId: j['staffId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'role': role.name,
        'token': token,
        'name': name,
        'memberId': memberId,
        'staffId': staffId,
      };
}
