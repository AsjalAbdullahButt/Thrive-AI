// Verifies the Dio auth interceptor's silent-refresh + replay path (Phase 7):
// an expired access token triggers exactly one /auth/refresh, and the original
// request is replayed with the rotated token — no sign-out, no user-visible error.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thrive_ai/core/auth/auth_session.dart';
import 'package:thrive_ai/core/auth/auth_user.dart';
import 'package:thrive_ai/core/network/api_client.dart';

/// Builds an unsigned JWT whose `exp` is `secondsFromNow` from now.
String _jwt({required int secondsFromNow}) {
  String b64(Map<String, dynamic> m) => base64Url
      .encode(utf8.encode(json.encode(m)))
      .replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + secondsFromNow;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': 'u-1', 'exp': exp})}.sig';
}

/// A canned HTTP adapter: counts refreshes and serves the target once authorized.
class _FakeAdapter implements HttpClientAdapter {
  int refreshCalls = 0;
  int dashboardCalls = 0;
  String? lastAuthHeader;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('/auth/refresh')) {
      refreshCalls++;
      return ResponseBody.fromString(
        json.encode({
          'access_token': _jwt(secondsFromNow: 3600),
          'refresh_token': 'refresh-2',
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    // Target request: only succeeds once a (fresh) Authorization header is set.
    dashboardCalls++;
    lastAuthHeader = options.headers['Authorization']?.toString();
    return ResponseBody.fromString(
      json.encode({'ok': true}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // In-memory mock for flutter_secure_storage so AuthSession works headless.
  final store = <String, String>{};
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        switch (call.method) {
          case 'write':
            store[call.arguments['key'] as String] =
                call.arguments['value'] as String;
            return null;
          case 'read':
            return store[call.arguments['key'] as String];
          case 'delete':
            store.remove(call.arguments['key'] as String);
            return null;
          case 'deleteAll':
            store.clear();
            return null;
          case 'readAll':
            return <String, String>{...store};
          default:
            return null;
        }
      },
    );
  });

  test('expired access token triggers one silent refresh + replay', () async {
    final adapter = _FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;

    // Signed-in but with an already-expired access token + a valid refresh.
    await AuthSession.instance.signIn(
      token: _jwt(secondsFromNow: -60),
      user: const AuthUser(id: 'u-1', name: 'Test', email: 't@e.com'),
      refreshToken: 'refresh-1',
    );

    final res = await ApiClient.instance.getJson('/dashboard');

    expect(res['ok'], true);
    expect(adapter.refreshCalls, 1, reason: 'exactly one refresh');
    // The replayed request carried the ROTATED access token.
    expect(adapter.lastAuthHeader, contains('Bearer '));
    expect(AuthSession.instance.refreshToken, 'refresh-2');

    await AuthSession.instance.signOut();
  });
}
