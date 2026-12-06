/// Shop timezone helper: America/Chicago with US daylight saving rules.
/// Returned "shop" DateTimes are UTC-flagged values holding Chicago wall-clock fields.
class ShopTime {
  const ShopTime._();

  static int _nthSunday(int year, int month, int n) {
    final first = DateTime.utc(year, month, 1).weekday; // Mon=1..Sun=7
    final firstSunday = 1 + (7 - first) % 7;
    return firstSunday + 7 * (n - 1);
  }

  /// UTC offset of Chicago at the given instant.
  static Duration offsetAt(DateTime instant) {
    final utc = instant.toUtc();
    final start = DateTime.utc(utc.year, 3, _nthSunday(utc.year, 3, 2), 8); // 2:00 CST
    final end = DateTime.utc(utc.year, 11, _nthSunday(utc.year, 11, 1), 7); // 2:00 CDT
    final dst = !utc.isBefore(start) && utc.isBefore(end);
    return Duration(hours: dst ? -5 : -6);
  }

  /// "CST" or "CDT" at the given instant.
  static String abbreviationAt(DateTime instant) => offsetAt(instant).inHours == -5 ? 'CDT' : 'CST';

  /// Wall-clock time in Chicago (UTC-flagged).
  static DateTime toShop(DateTime instant) {
    final utc = instant.toUtc();
    return utc.add(offsetAt(utc));
  }

  /// The instant at which the shop-local day containing [instant] began.
  static DateTime startOfShopDay(DateTime instant) {
    final s = toShop(instant);
    final wallMidnight = DateTime.utc(s.year, s.month, s.day);
    var guess = wallMidnight.subtract(offsetAt(instant));
    final off = offsetAt(guess);
    guess = wallMidnight.subtract(off);
    return guess;
  }

  static int monthOf(DateTime instant) => toShop(instant).month;
  static int yearOf(DateTime instant) => toShop(instant).year;
}
