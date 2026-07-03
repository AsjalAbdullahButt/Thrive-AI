import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thrive_ai/core/network/api_client.dart';

/// Counts every request that actually reaches the (fake) network, so tests
/// can prove de-duplication and caching short-circuit real fetches.
class _CountingAdapter implements HttpClientAdapter {
  int fetches = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    fetches++;
    // Yield so concurrent callers overlap before the response resolves.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return ResponseBody.fromString(
      jsonEncode({'ok': true, 'n': fetches}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _CountingAdapter adapter;

  setUp(() {
    adapter = _CountingAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    ApiClient.instance.invalidate('/x');
    ApiClient.instance.invalidate('/y');
  });

  test('two concurrent getJsonCached calls share one underlying fetch',
      () async {
    final results = await Future.wait([
      ApiClient.instance.getJsonCached('/x'),
      ApiClient.instance.getJsonCached('/x'),
    ]);
    expect(adapter.fetches, 1);
    expect(results[0]['ok'], true);
    expect(results[1]['n'], results[0]['n']);
  });

  test('a call within the TTL is served from cache, not the network',
      () async {
    await ApiClient.instance.getJsonCached('/x');
    final second = await ApiClient.instance.getJsonCached('/x');
    expect(adapter.fetches, 1);
    expect(second['n'], 1);
  });

  test('invalidate() forces the next call back to the network', () async {
    await ApiClient.instance.getJsonCached('/x');
    ApiClient.instance.invalidate('/x');
    await ApiClient.instance.getJsonCached('/x');
    expect(adapter.fetches, 2);
  });

  test('different paths do not share cache entries', () async {
    await ApiClient.instance.getJsonCached('/x');
    await ApiClient.instance.getJsonCached('/y');
    expect(adapter.fetches, 2);
  });
}
