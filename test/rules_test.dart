import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hazelwick_pantry_rewards/core/format.dart';
import 'package:hazelwick_pantry_rewards/data/demo_store.dart';
import 'package:hazelwick_pantry_rewards/data/local_repository.dart';
import 'package:hazelwick_pantry_rewards/data/seed_loader.dart';
import 'package:hazelwick_pantry_rewards/domain/engine.dart';
import 'package:hazelwick_pantry_rewards/domain/models.dart';
import 'package:hazelwick_pantry_rewards/domain/shop_time.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

AppException? _thrown(void Function() f) {
  try {
    f();
  } on AppException catch (e) {
    return e;
  }
  return null;
}

Matcher _token(String t) => throwsA(isA<AppException>().having((e) => e.token, 'token', t));

void main() {
  group('shop time (America/Chicago)', () {
    test('standard and daylight offsets', () {
      expect(ShopTime.offsetAt(DateTime.utc(2026, 12, 6, 18)), const Duration(hours: -6));
      expect(ShopTime.offsetAt(DateTime.utc(2026, 7, 1, 18)), const Duration(hours: -5));
      // DST 2026 starts Sunday 8 March at 2:00 local (08:00 UTC).
      expect(ShopTime.offsetAt(DateTime.utc(2026, 3, 8, 7, 59)), const Duration(hours: -6));
      expect(ShopTime.offsetAt(DateTime.utc(2026, 3, 8, 8)), const Duration(hours: -5));
      // DST 2026 ends Sunday 1 November at 2:00 local CDT (07:00 UTC).
      expect(ShopTime.offsetAt(DateTime.utc(2026, 11, 1, 6, 59)), const Duration(hours: -5));
      expect(ShopTime.offsetAt(DateTime.utc(2026, 11, 1, 7)), const Duration(hours: -6));
    });

    test('shop midnight and month use the shop clock, not UTC', () {
      // 03:00 UTC on 1 Jan is still 31 Dec 21:00 in Chicago.
      expect(ShopTime.monthOf(DateTime.utc(2027, 1, 1, 3)), 12);
      expect(ShopTime.startOfShopDay(DateTime.utc(2026, 12, 6, 18)), DateTime.utc(2026, 12, 6, 6));
    });
  });

  group('seed loading', () {
    test('rebases every timestamp by now minus anchor', () {
      final later = kNow.add(const Duration(days: 10));
      final d = loadSeed(seedText(), later);
      final base = freshData();
      expect(d.members.first.createdAt.difference(base.members.first.createdAt), const Duration(days: 10));
      expect(d.events.last.createdAt.difference(base.events.last.createdAt), const Duration(days: 10));
      // A null endsAt stays null.
      expect(d.specials.firstWhere((s) => s.id == 'spc_002').endsAt, isNull);
    });

    test('birthdayThisMonth members get the current shop month', () {
      expect(freshData().members.firstWhere((m) => m.id == 'mem_001').dateOfBirth, '1990-12-01');
      final march = loadSeed(seedText(), DateTime.utc(2027, 3, 10, 18));
      expect(march.members.firstWhere((m) => m.id == 'mem_001').dateOfBirth, '1990-03-01');
      // Others keep their fixed month.
      expect(march.members.firstWhere((m) => m.id == 'mem_002').dateOfBirth, '1991-06-08');
    });
  });

  group('balances (4.2)', () {
    test('balance is the sum of event deltas, matched against the raw seed', () {
      final raw = jsonDecode(seedText()) as Map<String, dynamic>;
      final events = (raw['stampEvents'] as List).cast<Map<String, dynamic>>();
      final e = freshEngine();
      for (final m in e.data.members) {
        final mine = events.where((x) => x['memberId'] == m.id);
        final cur = mine.fold<int>(0, (a, x) => a + (x['delta'] as int));
        final earned = mine.where((x) => x['kind'] == 'stamp').length - mine.where((x) => x['kind'] == 'undo').length;
        final b = e.balanceFor(m.id);
        expect(b.currentStamps, cur, reason: m.fullName);
        expect(b.totalEarned, earned, reason: m.fullName);
        expect(b.rewardsAvailable, cur ~/ 12, reason: m.fullName);
      }
      expect(e.balanceFor('mem_001').currentStamps, 7);
      expect(e.balanceFor('mem_002').rewardsAvailable, 1);
    });

    test('redeem needs a full card, drops stamps and issues an RDM code', () {
      final e = freshEngine();
      expect(_thrown(() => e.redeemReward('mem_001'))?.token, 'NOT_ENOUGH_STAMPS');
      final code = e.redeemReward('mem_002');
      expect(code.code, matches(RegExp(r'^RDM-[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$')));
      expect(code.redeemed, isFalse);
      expect(e.balanceFor('mem_002').currentStamps, 0);
      expect(e.balanceFor('mem_002').rewardsAvailable, 0);
      expect(e.activity('mem_002').first.title, 'Reward redeemed: Free cinnamon bun');
    });
  });

  group('specials (4.6)', () {
    test('only active specials, sorted by end with nulls last', () {
      final ids = freshEngine().activeSpecials().map((s) => s.id).toList();
      expect(ids, ['spc_003', 'spc_001', 'spc_002']);
    });

    test('status covers upcoming, ended and withdrawn', () {
      final e = freshEngine();
      expect(e.specialDetail('spc_004').status, SpecialStatus.upcoming);
      expect(e.specialDetail('spc_005').status, SpecialStatus.ended);
      expect(e.specialDetail('spc_006').status, SpecialStatus.withdrawn);
      expect(_thrown(() => e.specialDetail('nope'))?.token, 'NOT_FOUND');
    });

    test('claim once, refuse inactive', () {
      final e = freshEngine();
      final code = e.claimSpecial('mem_001', 'spc_001');
      expect(code.code, startsWith('SP-'));
      expect(code.specialId, 'spc_001');
      expect(_thrown(() => e.claimSpecial('mem_001', 'spc_001'))?.token, 'ALREADY_CLAIMED');
      // Ava already claimed spc_002 in the seed.
      expect(_thrown(() => e.claimSpecial('mem_001', 'spc_002'))?.token, 'ALREADY_CLAIMED');
      for (final id in ['spc_004', 'spc_005', 'spc_006']) {
        expect(_thrown(() => e.claimSpecial('mem_001', id))?.token, 'SPECIAL_NOT_ACTIVE', reason: id);
      }
      expect(AppException.token('ALREADY_CLAIMED').message, 'You have already claimed this special.');
    });
  });

  group('birthday treat (4.7)', () {
    test('birthday month, once per year', () {
      final e = freshEngine();
      final member = e.memberById('mem_001');
      expect(isBirthdayEligible(member, e.codesFor('mem_001'), kNow), isTrue);
      final code = e.claimBirthday('mem_001');
      expect(code.code, startsWith('BD-'));
      expect(_thrown(() => e.claimBirthday('mem_001'))?.token, 'ALREADY_CLAIMED_THIS_YEAR');
      expect(isBirthdayEligible(member, e.codesFor('mem_001'), kNow), isFalse);
    });

    test('outside the birthday month is refused', () {
      final e = freshEngine();
      expect(_thrown(() => e.claimBirthday('mem_002'))?.token, 'NOT_BIRTHDAY_MONTH');
      // Cleo's treat last year does not matter: her month is November.
      expect(_thrown(() => e.claimBirthday('mem_003'))?.token, 'NOT_BIRTHDAY_MONTH');
    });
  });

  group('till (4.3 to 4.5)', () {
    test('lookup ignores spaces and case for member and one-time codes', () {
      final e = freshEngine();
      for (final text in ['204227', '204 227', ' 204  227 ']) {
        final r = e.lookup(text) as MemberLookup;
        expect(r.member.fullName, 'Ava Demo');
        expect(r.toNextTreat, 5);
        expect(r.balance.currentStamps, 7);
      }
      final c = e.lookup('rdm h4t9zb') as CodeLookup;
      expect(c.label, 'Free cinnamon bun');
      expect(c.memberName, 'Nora Specimen');
      expect(c.redeemed, isFalse);
      final sp = e.lookup('SP-N3R8WC') as CodeLookup;
      expect(sp.label, 'Free oat milk swap');
      expect(sp.redeemed, isTrue);
      expect(_thrown(() => e.lookup('000000'))?.token, 'NOT_FOUND');
      expect(_thrown(() => e.lookup('RDM-AAAAAA'))?.token, 'NOT_FOUND');
    });

    test('credit stamps, validate qty, duplicate guard needs a confirmation', () {
      final s = steppedEngine();
      final e = s.engine;
      expect(_thrown(() => e.creditStamps('stf_002', '204227', 0))?.token, 'INVALID_INPUT');
      expect(_thrown(() => e.creditStamps('stf_002', '204227', 11))?.token, 'INVALID_INPUT');
      expect(_thrown(() => e.creditStamps('stf_002', '999999', 1))?.token, 'NOT_FOUND');
      final first = e.creditStamps('stf_002', '204 227', 1);
      expect(first.balance.currentStamps, 8);
      expect(_thrown(() => e.creditStamps('stf_002', '204227', 1))?.token, 'CONFIRM_REQUIRED');
      expect(_thrown(() => e.creditStamps('stf_002', '204227', 1, confirmCode: '  '))?.token, 'CONFIRM_REQUIRED');
      expect(e.creditStamps('stf_002', '204227', 2, confirmCode: 'x').balance.currentStamps, 10);
      // A different staff member is not blocked by the guard.
      expect(e.creditStamps('stf_003', '204227', 1).balance.currentStamps, 11);
      // After two minutes the guard lifts.
      s.advance(const Duration(minutes: 2, seconds: 1));
      expect(e.creditStamps('stf_002', '204227', 1).balance.currentStamps, 12);
    });

    test('undo: confirmation, recency and only once', () {
      final s = steppedEngine();
      final e = s.engine;
      expect(_thrown(() => e.undoLastStamp('stf_002', '204227', confirmCode: 'x'))?.token, 'NOTHING_TO_UNDO');
      e.creditStamps('stf_002', '204227', 1);
      expect(_thrown(() => e.undoLastStamp('stf_002', '204227'))?.token, 'CONFIRM_REQUIRED');
      final undone = e.undoLastStamp('stf_002', '204227', confirmCode: 'x');
      expect(undone.balance.currentStamps, 7);
      expect(undone.balance.totalEarned, 7);
      expect(e.activity('mem_001').any((a) => a.title == 'Stamp removed' && a.delta == -1), isTrue);
      // The latest stamp is now an old one: nothing recent to undo.
      expect(_thrown(() => e.undoLastStamp('stf_002', '204227', confirmCode: 'x'))?.token, 'NOTHING_TO_UNDO');
      // Too old after ten minutes.
      e.creditStamps('stf_002', '204227', 1, confirmCode: 'x'); // duplicate guard applies, confirm it
      s.advance(const Duration(minutes: 10, seconds: 1));
      expect(_thrown(() => e.undoLastStamp('stf_002', '204227', confirmCode: 'x'))?.token, 'NOTHING_TO_UNDO');
    });

    test('redeem a code once, never twice, never for an ended special', () {
      final s = steppedEngine();
      final e = s.engine;
      final r = e.redeemCode('stf_002', 'rdm-h4t9zb');
      expect(r.label, 'Free cinnamon bun');
      expect(r.code.redeemedAt, isNotNull);
      expect(r.code.redeemedByStaffId, 'stf_002');
      expect(_thrown(() => e.redeemCode('stf_002', 'RDM-H4T9ZB'))?.token, 'ALREADY_REDEEMED');
      expect(_thrown(() => e.redeemCode('stf_002', 'RDM-ZZZZZZ'))?.token, 'NOT_FOUND');
      final sp = e.claimSpecial('mem_001', 'spc_003'); // ends 7 Dec 06:00 UTC
      s.advance(const Duration(hours: 13));
      expect(_thrown(() => e.redeemCode('stf_002', sp.code))?.token, 'SPECIAL_ENDED');
    });

    test('retired staff cannot act', () {
      final e = freshEngine();
      expect(_thrown(() => e.creditStamps('stf_004', '204227', 1))?.token, 'UNAUTHORIZED');
    });
  });

  group('owner numbers', () {
    test('match counts computed straight from the raw seed', () {
      final raw = jsonDecode(seedText()) as Map<String, dynamic>;
      final events = (raw['stampEvents'] as List).cast<Map<String, dynamic>>();
      final codes = (raw['codes'] as List).cast<Map<String, dynamic>>();
      final members = (raw['members'] as List).cast<Map<String, dynamic>>();
      DateTime t(String s) => DateTime.parse(s).toUtc();
      int net(DateTime since) => events.where((x) => !t(x['createdAt']).isBefore(since)).fold<int>(0, (a, x) {
            if (x['kind'] == 'stamp') return a + 1;
            if (x['kind'] == 'undo') return a - 1;
            return a;
          });
      final n = freshEngine().ownerNumbers();
      expect(n.members, members.where((m) => m['deletedAt'] == null).length);
      expect(n.stampsToday, net(DateTime.utc(2026, 12, 6, 6)));
      expect(n.stamps7d, net(kNow.subtract(const Duration(days: 7))));
      expect(n.stamps30d, net(kNow.subtract(const Duration(days: 30))));
      expect(
        n.active30d,
        events
            .where((x) => x['kind'] == 'stamp' && !t(x['createdAt']).isBefore(kNow.subtract(const Duration(days: 30))))
            .map((x) => x['memberId'])
            .toSet()
            .length,
      );
      int redeemed(String k) => codes.where((c) => c['kind'] == k && c['redeemedAt'] != null).length;
      expect(n.rewardsRedeemed, redeemed('reward'));
      expect(n.birthdaysRedeemed, redeemed('birthday'));
      expect(n.specialsRedeemed, redeemed('special'));
      expect([n.rewardsRedeemed, n.birthdaysRedeemed, n.specialsRedeemed], [1, 1, 2]);
    });

    test('credits move the stamp counters', () {
      final e = freshEngine();
      final before = e.ownerNumbers();
      e.creditStamps('stf_002', '204227', 3);
      final after = e.ownerNumbers();
      expect(after.stampsToday, before.stampsToday + 3);
      expect(after.stamps7d, before.stamps7d + 3);
      expect(after.stamps30d, before.stamps30d + 3);
    });
  });

  group('shop clock consistency', () {
    // Cookie happy hour: starts 5 Dec 18:00Z, ends 7 Dec 06:00Z in the seed (anchor 6 Dec 18:00Z).
    Special cookie(PantryEngine e) => e.specialDetail('spc_003').special;

    test('status and the printed end time use the same instant, whatever the install time', () {
      for (var hour = 0; hour < 24; hour += 3) {
        final install = DateTime.utc(2026, 12, 9, hour, 49);
        final e = freshEngine(now: install);
        final s = cookie(e);
        // Rebasing keeps the 12 hour distance from install to end.
        expect(s.endsAt!.difference(install), const Duration(hours: 12));
        expect(e.specialStatus(s), SpecialStatus.active);
        final shopEnd = ShopTime.toShop(s.endsAt!);
        final h12 = shopEnd.hour % 12 == 0 ? 12 : shopEnd.hour % 12;
        final label = specialEndLabel(s);
        expect(label, contains(keepTogether('$h12:49 ${shopEnd.hour < 12 ? 'AM' : 'PM'} CST')));
      }
    });

    test('status flips to ended exactly at the printed end instant', () {
      final data = freshData();
      final end = data.specials.firstWhere((s) => s.id == 'spc_003').endsAt!;
      var t = end.subtract(const Duration(seconds: 1));
      final e = PantryEngine(data, now: () => t);
      expect(e.specialStatus(cookie(e)), SpecialStatus.active);
      t = end;
      expect(e.specialStatus(cookie(e)), SpecialStatus.ended);
    });

    test('device zone never matters: the same instant prints the same text', () {
      final utc = DateTime.utc(2026, 12, 7, 6);
      final local = utc.toLocal();
      expect(ShopTime.toShop(local), ShopTime.toShop(utc));
      final a = Special(id: 'x', title: 't', description: '', imagePath: null, startsAt: utc, endsAt: utc, active: true, createdAt: utc);
      final b = Special(id: 'x', title: 't', description: '', imagePath: null, startsAt: local, endsAt: local, active: true, createdAt: utc);
      expect(specialEndLabel(a), specialEndLabel(b));
      expect(specialEndLabel(a), keepTogether('Ends Mon, 12:00 AM CST'));
    });

    test('summer prints CDT, winter CST', () {
      expect(ShopTime.abbreviationAt(DateTime.utc(2026, 7, 1, 18)), 'CDT');
      expect(ShopTime.abbreviationAt(DateTime.utc(2026, 12, 6, 18)), 'CST');
    });

    test('date phrases hold together: no plain spaces inside a phrase', () {
      final text = specialAvailability(cookie(freshEngine()));
      for (final line in text.split('\n')) {
        // Every space inside a phrase is non-breaking.
        expect(line.contains(RegExp(r'[0-9] [AP]M')), isFalse, reason: line);
        expect(line.contains(' '), isFalse);
        expect(line.startsWith('Starts\u00A0') || line.startsWith('Ends\u00A0'), isTrue, reason: line);
      }
    });
  });

  group('formatting', () {
    test('member codes and relative times', () {
      expect(formatMemberCode('204227'), '204 227');
      final now = DateTime.utc(2026, 12, 6, 20, 14); // 2:14 PM Chicago
      expect(relativeTime(now, now), keepTogether('Today, 2:14 PM'));
      expect(relativeTime(DateTime.utc(2026, 12, 5, 22, 47), now), keepTogether('Yesterday, 4:47 PM'));
      expect(relativeTime(DateTime.utc(2026, 12, 2, 22, 47), now), keepTogether('Wed, 4:47 PM'));
      expect(relativeTime(DateTime.utc(2026, 5, 14, 21, 47), now), keepTogether('14 May, 4:47 PM'));
      final s = freshEngine().specialDetail('spc_001').special; // ends 9 Dec 18:00Z
      expect(specialEndLabel(s), keepTogether('Ends Wed, 12:00 PM CST'));
      expect(specialEndLabel(freshEngine().specialDetail('spc_002').special), 'While it lasts');
    });

    test('no dashes in user facing error text', () {
      for (final m in AppException.messages.values) {
        expect(m.contains('—') || m.contains('–'), isFalse, reason: m);
      }
    });
  });

  group('local repository and persistence', () {
    Future<DemoStore> open(SharedPreferences p) => DemoStore.open(p, seed: () async => seedText(), clock: () => kNow);

    test('state persists across reopen and reset restores the seed', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var store = await open(prefs);
      final repo = LocalRepository(store, now: () => kNow);
      repo.attach(await repo.createSession(Role.customer, memberId: 'mem_001'));
      await repo.claimSpecial('spc_001');
      expect((await repo.getCodes()).length, 2);

      store = await open(prefs); // "reload"
      final again = LocalRepository(store, now: () => kNow);
      again.attach(await again.createSession(Role.customer, memberId: 'mem_001'));
      expect((await again.getCodes()).length, 2);
      expect(await again.getClaimedSpecialIds(), {'spc_001', 'spc_002'});

      await again.resetDemo();
      expect((await again.getCodes()).length, 1);
    });

    test('role guards: signed out and wrong role are refused', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = LocalRepository(await open(await SharedPreferences.getInstance()), now: () => kNow);
      await expectLater(repo.getBalance(), _token('UNAUTHORIZED'));
      repo.attach(await repo.createSession(Role.customer, memberId: 'mem_001'));
      await expectLater(repo.getOwnerNumbers(), _token('FORBIDDEN'));
      await expectLater(repo.lookup('204227'), _token('FORBIDDEN'));
      await expectLater(repo.createSession(Role.staff, staffId: 'stf_004'), _token('FORBIDDEN'));
    });
  });
}
