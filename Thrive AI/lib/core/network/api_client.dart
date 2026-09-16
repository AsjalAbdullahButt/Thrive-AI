import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../auth/auth_session.dart';
import '../config/api_base_url_override.dart';
import '../config/app_config.dart';
import '../navigation/root_navigator.dart';
import '../routing/app_routes.dart';
import '../theme/app_colors.dart';
import 'api_exception.dart';

/// The single typed HTTP client for the app. Wraps [Dio] with:
///  - a base URL from [ApiBaseUrlOverride] (falls back to [AppConfig],
///    itself overridable via --dart-define),
///  - a request interceptor that attaches `Authorization: Bearer <jwt>`,
///  - an error interceptor that maps failures to [ApiException] and, on a 401
///    for an authenticated request, clears the session and returns to the entry
///    screen.
///
/// Use the [getJson]/[postJson] helpers — they throw [ApiException] (never a
/// raw [DioException]) so callers show a clean, on-theme message.
class ApiClient {
  ApiClient._() {
    // Cached GETs are per-account data: drop them on any auth change
    // (sign-in, sign-out, expiry) so a new session never sees stale rows.
    AuthSession.instance.addListener(_clearCache);
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiBaseUrlOverride.instance.apiBaseUrl,
        connectTimeout: const Duration(
          seconds: AppConfig.connectTimeoutSeconds,
        ),
        receiveTimeout: const Duration(
          seconds: AppConfig.receiveTimeoutSeconds,
        ),
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // The /auth/refresh call itself must bypass token handling, or an
          // expired access token would block its own renewal.
          if (options.extra['is_refresh'] == true) {
            return handler.next(options);
          }
          var token = AuthSession.instance.token;
          if (token != null && token.isNotEmpty) {
            // Expiry pre-check: if the stored JWT is already past its `exp`,
            // don't waste a doomed round-trip — try ONE silent refresh; if
            // that fails, trigger the existing session-expiry flow and fail
            // this request as a 401.
            if (_isTokenExpired(token)) {
              final refreshed = await _tryRefresh();
              if (!refreshed) {
                _expireSession();
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    response:
                        Response(requestOptions: options, statusCode: 401),
                    type: DioExceptionType.badResponse,
                  ),
                );
              }
              token = AuthSession.instance.token;
            }
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (e, handler) async {
          // Only an authenticated request hitting 401 means the token expired —
          // log out + bounce to entry. A 401 on login/google (no token sent)
          // is just bad credentials and must NOT wipe state or redirect.
          final sentAuth =
              e.requestOptions.headers.containsKey('Authorization');
          final isRefreshCall = e.requestOptions.extra['is_refresh'] == true;
          final alreadyRetried = e.requestOptions.extra['auth_retry'] == true;
          if (e.response?.statusCode == 401 &&
              sentAuth &&
              !isRefreshCall &&
              !alreadyRetried) {
            // Before the sign-out path: attempt ONE silent refresh and replay
            // the original request with the new access token (Phase 4).
            final refreshed = await _tryRefresh();
            if (refreshed) {
              final opts = e.requestOptions;
              opts.extra['auth_retry'] = true; // one replay only
              opts.headers['Authorization'] =
                  'Bearer ${AuthSession.instance.token}';
              try {
                final res = await _dio.fetch<dynamic>(opts);
                return handler.resolve(res);
              } on DioException catch (err) {
                return handler.next(err);
              }
            }
            // Record a one-shot reason and surface a themed notice instead of a
            // silent bounce (flaw #13), then redirect to the entry screen.
            _expireSession();
          }
          handler.next(e);
        },
      ),
    );

    // Retry idempotent GETs on transient network errors (flaw #4): max 2
    // retries with exponential backoff (300ms, 900ms), only on timeouts /
    // connection errors — never on a server response (4xx/5xx).
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (e, handler) async {
          final opts = e.requestOptions;
          const backoff = [
            Duration(milliseconds: 300),
            Duration(milliseconds: 900),
          ];
          final attempt = (opts.extra['retry_attempt'] as int?) ?? 0;
          final isGet = opts.method.toUpperCase() == 'GET';
          final isTransient =
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionError;
          if (isGet && isTransient && attempt < backoff.length) {
            await Future<void>.delayed(backoff[attempt]);
            opts.extra['retry_attempt'] = attempt + 1;
            try {
              final res = await _dio.fetch<dynamic>(opts);
              return handler.resolve(res);
            } on DioException catch (err) {
              return handler.next(err);
            }
          }
          handler.next(e);
        },
      ),
    );
  }

  /// Shared in-flight refresh: concurrent 401s/expiries await the same future
  /// so a burst of failing requests triggers exactly one /auth/refresh call.
  Future<bool>? _refreshInflight;

  Future<bool> _tryRefresh() {
    final inflight = _refreshInflight;
    if (inflight != null) return inflight;
    final future = _doRefresh().whenComplete(() => _refreshInflight = null);
    _refreshInflight = future;
    return future;
  }

  Future<bool> _doRefresh() async {
    final refresh = AuthSession.instance.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final res = await _dio.post(
        '/auth/refresh',
        data: {'refresh_token': refresh},
        options: Options(extra: {'is_refresh': true}),
      );
      final data = res.data;
      if (data is! Map) return false;
      final access = (data['access_token'] ?? '').toString();
      final newRefresh = (data['refresh_token'] ?? '').toString();
      if (access.isEmpty || newRefresh.isEmpty) return false;
      await AuthSession.instance.updateTokens(
        token: access,
        refreshToken: newRefresh,
      );
      return true;
    } catch (_) {
      return false; // fall through to the existing expiry flow
    }
  }

  /// The existing session-expiry flow: clear state, themed notice, back to
  /// the entry screen.
  void _expireSession() {
    AuthSession.instance.signOut(expired: true);
    _showSessionExpired();
    rootNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.home,
      (route) => false,
    );
  }

  void _showSessionExpired() {
    final reason = AuthSession.instance.consumeExpiredReason();
    if (reason == null) return;
    rootMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(reason),
          backgroundColor: AppColors.navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  static final ApiClient instance = ApiClient._();

  late final Dio _dio;

  Dio get dio => _dio;

  /// Applies a new base URL to the live client (e.g. after a debug-only
  /// override is changed in settings), without needing an app restart.
  void updateBaseUrl(String baseUrl) => _dio.options.baseUrl = baseUrl;

  /// In-flight GET de-duplication: identical concurrent GETs share one Future.
  final Map<String, Future<Object?>> _inflight = {};

  /// Short-TTL response cache for read-only GETs (key: path + sorted query).
  final Map<String, (DateTime, Object?)> _cache = {};

  String _cacheKey(String path, Map<String, dynamic>? query) {
    if (query == null || query.isEmpty) return path;
    final entries = query.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return '$path?${entries.map((e) => '${e.key}=${e.value}').join('&')}';
  }

  /// Core cached-GET: dedupe identical in-flight requests and serve responses
  /// younger than [ttl] from the cache. [fetch] performs the real request.
  Future<T> _cachedGet<T>(
    String path,
    Map<String, dynamic>? query,
    Duration ttl,
    Future<T> Function() fetch,
  ) async {
    final key = _cacheKey(path, query);
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.$1) < ttl) {
      return cached.$2 as T;
    }
    final pending = _inflight[key];
    if (pending != null) return (await pending) as T;
    final future = () async {
      try {
        final data = await fetch();
        _cache[key] = (DateTime.now(), data);
        return data as Object?;
      } finally {
        unawaited(_inflight.remove(key));
      }
    }();
    _inflight[key] = future;
    return (await future) as T;
  }

  /// GET returning a JSON object, de-duplicated and cached for [ttl].
  Future<Map<String, dynamic>> getJsonCached(
    String path, {
    Map<String, dynamic>? query,
    Duration ttl = const Duration(seconds: 20),
  }) =>
      _cachedGet(path, query, ttl, () => getJson(path, query: query));

  /// GET returning a JSON list, de-duplicated and cached for [ttl].
  Future<List<dynamic>> getListCached(
    String path, {
    Map<String, dynamic>? query,
    Duration ttl = const Duration(seconds: 20),
  }) =>
      _cachedGet(path, query, ttl, () => getList(path, query: query));

  /// Drop cached responses for [path] (all query variants). Call after a
  /// mutation that affects data served from that path.
  void invalidate(String path) {
    _cache.removeWhere((key, _) => key == path || key.startsWith('$path?'));
  }

  void _clearCache() => _cache.clear();

  /// True when the JWT's `exp` claim is already in the past. Decoded locally —
  /// no network. Malformed tokens are treated as NOT expired so the server
  /// stays the source of truth for anything unexpected.
  bool _isTokenExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = json.decode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return false;
      return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? data,
  }) async {
    try {
      final res = await _dio.post(path, data: data);
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? data,
  }) async {
    try {
      final res = await _dio.patch(path, data: data);
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      return _asMap(res.data);
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<List<dynamic>> getList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      final data = res.data;
      return data is List ? data : const [];
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Map<String, dynamic> _asMap(Object? data) =>
      data is Map<String, dynamic> ? data : <String, dynamic>{};

  /// Translate a [DioException] into a user-safe [ApiException].
  ApiException _map(DioException e) {
    final res = e.response;
    if (res != null) {
      return ApiException(
        _messageFromBody(res.data) ?? _statusMessage(res.statusCode),
        statusCode: res.statusCode,
      );
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          'The connection timed out. Please try again.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          'Can’t reach the server. Check your connection and try again.',
        );
      case DioExceptionType.cancel:
        return const ApiException('Request cancelled.');
      default:
        return const ApiException('Something went wrong. Please try again.');
    }
  }

  /// Pull a readable message out of a FastAPI error body.
  /// HTTPException -> {"detail": "..."}; validation -> {"detail": [{msg,...}]}.
  String? _messageFromBody(Object? data) {
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String) return _sanitizeDetail(detail);
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] != null) {
          return _sanitizeDetail(
            first['msg'].toString().replaceFirst('Value error, ', ''),
          );
        }
      }
    }
    return null;
  }

  /// Refuses to surface a leaked backend stack trace as a user-facing message.
  static const _leakMarkers = ['Traceback', 'Exception', '  File "', 'at 0x'];

  String? _sanitizeDetail(String detail) {
    if (detail.length > 200) return null;
    if (_leakMarkers.any(detail.contains)) return null;
    return detail;
  }

  String _statusMessage(int? code) {
    switch (code) {
      case 400:
        return 'That request couldn’t be processed.';
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'You don’t have access to that.';
      case 404:
        return 'We couldn’t find what you were looking for.';
      case 409:
        return 'That already exists.';
      case 422:
        return 'Please check the details you entered.';
      case 429:
        return 'Too many requests. Please slow down and try again.';
      default:
        return 'The server had a problem. Please try again shortly.';
    }
  }
}
