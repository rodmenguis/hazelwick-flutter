import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hazelwick_pantry_rewards/data/remote_repository.dart';
import 'package:hazelwick_pantry_rewards/domain/models.dart';
import 'package:hazelwick_pantry_rewards/router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  group('RemoteRepository', () {
    test('sends bearer token and parses API.md shapes', () async {
      final seen = <http.BaseRequest>[];
      final client = MockClient((req) async {
        seen.add(req);
        if (req.url.path == '/api/session') {
          return _json({
            'token': 'tok_1',
            'role': 'customer',
            'member': {'id': 'mem_001', 'fullName': 'Ava Demo'},
          });
        }
        if (req.url.path == '/api/me/balance') {
          return _json({'currentStamps': 7, 'totalEarned': 7, 'rewardsAvailable': 0});
        }
        if (req.url.path == '/api/till/lookup') {
          return _json({
            'type': 'member',
            'member': {'id': 'mem_001', 'fullName': 'Ava Demo', 'memberCode': '204227'},
            'balance': {'currentStamps': 7, 'totalEarned': 7, 'rewardsAvailable': 0},
            'stampsPerCard': 12,
            'maxStampsPerOrder': 10,
            'toNextTreat': 5,
          });
        }
        return _json({'error': 'NOT_FOUND', 'message': 'We could not find that code.'}, 404);
      });
      final repo = RemoteRepository('http://example.test/', client: client);
      final session = await repo.createSession(Role.customer, memberId: 'mem_001');
      expect(session.token, 'tok_1');
      expect(session.name, 'Ava Demo');
      repo.attach(session);
      final b = await repo.getBalance();
      expect(b.currentStamps, 7);
      expect(seen.last.headers['Authorization'], 'Bearer tok_1');
      expect(seen.last.url.toString(), 'http://example.test/api/me/balance');
      final r = await repo.lookup('204 227') as MemberLookup;
      expect(r.toNextTreat, 5);
      expect(seen.last.url.queryParameters['code'], '204 227');
    });

    test('maps API errors to tokens and network failures to NETWORK', () async {
      final repo = RemoteRepository(
        'http://example.test',
        client: MockClient((_) async => _json({'error': 'ALREADY_REDEEMED', 'message': 'That code has already been used.'}, 409)),
      );
      await expectLater(
        repo.redeemCode('RDM-AAAAAA'),
        throwsA(isA<AppException>().having((e) => e.token, 'token', 'ALREADY_REDEEMED')),
      );
      final down = RemoteRepository('http://example.test', client: MockClient((_) async => throw Exception('offline')));
      await expectLater(down.getSettings(), throwsA(isA<AppException>().having((e) => e.token, 'token', 'NETWORK')));
    });
  });

  group('router redirects', () {
    test('signed out users only reach public routes', () {
      expect(redirectFor(session: null, uri: Uri.parse('/')), isNull);
      expect(redirectFor(session: null, uri: Uri.parse('/signin')), isNull);
      expect(redirectFor(session: null, uri: Uri.parse('/special/spc_001')), isNull);
      expect(redirectFor(session: null, uri: Uri.parse('/card')), '/');
      expect(redirectFor(session: null, uri: Uri.parse('/till')), '/');
      expect(redirectFor(session: null, uri: Uri.parse('/owner/numbers')), '/');
    });

    test('each role lands on its home and cannot cross over', () {
      expect(redirectFor(session: customerAva, uri: Uri.parse('/')), '/card');
      expect(redirectFor(session: staffSam, uri: Uri.parse('/signin')), '/till');
      expect(redirectFor(session: ownerOlive, uri: Uri.parse('/')), '/owner/numbers');
      expect(redirectFor(session: customerAva, uri: Uri.parse('/till')), '/card');
      expect(redirectFor(session: staffSam, uri: Uri.parse('/owner/numbers')), '/till');
      expect(redirectFor(session: ownerOlive, uri: Uri.parse('/till')), isNull);
    });

    test('sign in returns a customer to the special they came from', () {
      final uri = Uri.parse('/signin?from=${Uri.encodeComponent('/special/spc_001')}');
      expect(redirectFor(session: customerAva, uri: uri), '/special/spc_001');
      expect(redirectFor(session: staffSam, uri: uri), '/till');
    });
  });
}
