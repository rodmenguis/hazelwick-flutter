import 'dart:convert';

import '../domain/engine.dart';
import '../domain/shop_time.dart';

const _timestampKeys = {'createdAt', 'startsAt', 'endsAt', 'redeemedAt', 'deletedAt', 'revokedAt'};

/// Parses seed.json and rebases it to [now]:
/// every timestamp is shifted by (now minus meta.anchor), and members flagged
/// birthdayThisMonth get the current shop-timezone month in their date of birth.
DemoData loadSeed(String seedJson, DateTime now) {
  final root = jsonDecode(seedJson) as Map<String, dynamic>;
  final anchor = DateTime.parse((root['meta'] as Map<String, dynamic>)['anchor'] as String).toUtc();
  final shift = now.toUtc().difference(anchor);
  final shopMonth = ShopTime.monthOf(now);

  dynamic walk(dynamic node, [String? key]) {
    if (node is Map<String, dynamic>) {
      return {for (final e in node.entries) e.key: walk(e.value, e.key)};
    }
    if (node is List) return [for (final v in node) walk(v)];
    if (node is String && key != null && _timestampKeys.contains(key)) {
      return DateTime.parse(node).toUtc().add(shift).toIso8601String();
    }
    return node;
  }

  final shifted = walk(root) as Map<String, dynamic>;
  for (final m in (shifted['members'] as List).cast<Map<String, dynamic>>()) {
    if (m['birthdayThisMonth'] == true) {
      final dob = m['dateOfBirth'] as String; // YYYY-MM-DD
      final mm = shopMonth.toString().padLeft(2, '0');
      m['dateOfBirth'] = '${dob.substring(0, 4)}-$mm-${dob.substring(8, 10)}';
    }
  }
  return DemoData.fromJson(shifted);
}
