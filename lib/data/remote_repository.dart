import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/models.dart';
import '../domain/repository.dart';

/// Calls the HTTP API described in API.md. Only constructed when the user
/// switches "Use server" on.
class RemoteRepository implements Repository {
  RemoteRepository(String baseUrl, {http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _base = baseUrl.trim().replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  final String _base;
  final http.Client _client;
  final Duration timeout;
  Session? _session;

  @override
  void attach(Session? session) => _session = session;

  Uri _uri(String path, [Map<String, String>? query]) {
    final u = Uri.parse('$_base/api$path');
    return query == null ? u : u.replace(queryParameters: query);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_session != null) 'Authorization': 'Bearer ${_session!.token}',
      };

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final req = http.Request(method, _uri(path, query))..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(req).timeout(timeout));
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException.token('NETWORK');
    }
    dynamic decoded;
    if (res.body.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        throw AppException.token('NETWORK');
      }
    }
    if (res.statusCode >= 400) {
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        final token = decoded['error'] as String;
        throw AppException(token, (decoded['message'] as String?) ?? AppException.token(token).message);
      }
      throw AppException.token('NETWORK');
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _obj(String method, String path, {Map<String, String>? query, Object? body}) async =>
      (await _send(method, path, query: query, body: body)) as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> _list(String path, {Map<String, String>? query}) async =>
      ((await _send('GET', path, query: query)) as List).cast<Map<String, dynamic>>();

  @override
  Future<Settings> getSettings() async => Settings.fromJson(await _obj('GET', '/settings'));

  @override
  Future<List<SpecialDetail>> getActiveSpecials() async => [
        for (final j in await _list('/specials')) SpecialDetail.fromJson({...j, 'status': 'active'}),
      ];

  @override
  Future<SpecialDetail> getSpecial(String id) async =>
      SpecialDetail.fromJson(await _obj('GET', '/specials/${Uri.encodeComponent(id)}'));

  @override
  Future<List<MemberSummary>> getDemoMembers() async => [
        for (final j in await _list('/demo/members')) MemberSummary.fromJson(j),
      ];

  @override
  Future<Session> createSession(Role role, {String? memberId, String? staffId}) async {
    final j = await _obj('POST', '/session', body: {
      'role': role.name,
      'memberId': ?memberId,
      'staffId': ?staffId,
    });
    final name = role == Role.customer
        ? (j['member'] as Map<String, dynamic>)['fullName'] as String
        : (j['staff'] as Map<String, dynamic>)['fullName'] as String;
    return Session(
      role: role,
      token: j['token'] as String,
      name: name,
      memberId: role == Role.customer ? (j['member'] as Map<String, dynamic>)['id'] as String : null,
      staffId: role == Role.customer ? null : (j['staff'] as Map<String, dynamic>)['id'] as String,
    );
  }

  @override
  Future<void> resetDemo() async {
    await _obj('POST', '/demo/reset');
  }

  @override
  Future<Member> getMe() async => Member.fromJson(await _obj('GET', '/me'));

  @override
  Future<Balance> getBalance() async => Balance.fromJson(await _obj('GET', '/me/balance'));

  @override
  Future<List<ActivityItem>> getActivity({int limit = 5}) async => [
        for (final j in await _list('/me/activity', query: {'limit': '$limit'})) ActivityItem.fromJson(j),
      ];

  @override
  Future<List<Code>> getCodes() async => [for (final j in await _list('/me/codes')) Code.fromJson(j)];

  @override
  Future<Set<String>> getClaimedSpecialIds() async =>
      ((await _obj('GET', '/me/claims'))['specialIds'] as List).cast<String>().toSet();

  @override
  Future<Code> redeemReward() async => Code.fromJson(await _obj('POST', '/me/rewards/redeem'));

  @override
  Future<Code> claimBirthday() async => Code.fromJson(await _obj('POST', '/me/birthday'));

  @override
  Future<Code> claimSpecial(String specialId) async =>
      Code.fromJson(await _obj('POST', '/specials/${Uri.encodeComponent(specialId)}/claim'));

  @override
  Future<LookupResult> lookup(String code) async =>
      LookupResult.fromJson(await _obj('GET', '/till/lookup', query: {'code': code}));

  @override
  Future<CreditResult> creditStamps(String memberCode, int qty, {String? confirmCode}) async =>
      CreditResult.fromJson(await _obj('POST', '/till/stamps', body: {
        'memberCode': memberCode.replaceAll(RegExp(r'\s+'), ''),
        'qty': qty,
        if (confirmCode != null && confirmCode.isNotEmpty) 'confirmCode': confirmCode,
      }));

  @override
  Future<UndoResult> undoLastStamp(String memberCode, {required String confirmCode}) async =>
      UndoResult.fromJson(await _obj('POST', '/till/undo', body: {
        'memberCode': memberCode.replaceAll(RegExp(r'\s+'), ''),
        'confirmCode': confirmCode,
      }));

  @override
  Future<RedeemResult> redeemCode(String code) async =>
      RedeemResult.fromJson(await _obj('POST', '/till/redeem', body: {'code': code}));

  @override
  Future<OwnerNumbers> getOwnerNumbers() async => OwnerNumbers.fromJson(await _obj('GET', '/owner/numbers'));
}
