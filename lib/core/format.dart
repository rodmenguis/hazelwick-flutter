import 'package:intl/intl.dart';

import '../domain/models.dart';
import '../domain/shop_time.dart';

/// "204227" becomes "204 227".
String formatMemberCode(String code) {
  final d = code.replaceAll(RegExp(r'\s+'), '');
  if (d.length == 6) return '${d.substring(0, 3)} ${d.substring(3)}';
  return code;
}

/// Keeps a date or time phrase on one line: every space (including the narrow
/// no-break space newer intl versions put before AM/PM) becomes U+00A0.
String keepTogether(String s) => s.replaceAll(RegExp('[ \u202F]'), '\u00A0');

/// Shop-zone clock text for an instant, e.g. "Ends Sun 6 Dec, 8:49 PM CST". The zone is always
/// stated because the shop is pinned to America/Chicago, whatever zone the device is set to.
String _shopStamp(String prefix, DateFormat f, DateTime instant) =>
    keepTogether('$prefix${f.format(ShopTime.toShop(instant))} ${ShopTime.abbreviationAt(instant)}');

final DateFormat _time = DateFormat('h:mm a');
final DateFormat _weekdayTime = DateFormat('EEE, h:mm a');
final DateFormat _dayMonthTime = DateFormat('d MMM, h:mm a');
final DateFormat _weekdayDayTime = DateFormat('EEE d MMM, h:mm a');

/// "Today, 2:14 PM", "Yesterday, 4:47 PM", "Tue, 4:47 PM" (under 7 days) or "14 May, 4:47 PM".
String relativeTime(DateTime at, DateTime now) {
  final a = ShopTime.toShop(at);
  final n = ShopTime.toShop(now);
  final dayA = DateTime.utc(a.year, a.month, a.day);
  final dayN = DateTime.utc(n.year, n.month, n.day);
  final diff = dayN.difference(dayA).inDays;
  if (diff <= 0) return keepTogether('Today, ${_time.format(a)}');
  if (diff == 1) return keepTogether('Yesterday, ${_time.format(a)}');
  if (diff < 7) return keepTogether(_weekdayTime.format(a));
  return keepTogether(_dayMonthTime.format(a));
}

/// "Ends Tue, 8:00 PM" or "While it lasts".
String specialEndLabel(Special s) {
  if (s.endsAt == null) return 'While it lasts';
  return _shopStamp('Ends ', _weekdayTime, s.endsAt!);
}

/// Longer availability text for the detail screen.
String specialAvailability(Special s) {
  if (s.startsAt == null && s.endsAt == null) return 'While it lasts';
  final parts = <String>[];
  if (s.startsAt != null) parts.add(_shopStamp('Starts ', _weekdayDayTime, s.startsAt!));
  if (s.endsAt != null) parts.add(_shopStamp('Ends ', _weekdayDayTime, s.endsAt!));
  return parts.join('\n');
}

String codeKindLabel(CodeKind k) => switch (k) {
      CodeKind.reward => 'Free treat',
      CodeKind.birthday => 'Birthday treat',
      CodeKind.special => 'Special',
    };

String specialStatusLabel(SpecialStatus s) => switch (s) {
      SpecialStatus.active => 'Active',
      SpecialStatus.upcoming => 'Not started',
      SpecialStatus.ended => 'Ended',
      SpecialStatus.withdrawn => 'Ended',
    };
