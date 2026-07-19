import 'dart:async';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../auth/session_store.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient(this._sessions, {Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: const String.fromEnvironment(
                'HEPET_API_URL',
                defaultValue: 'http://10.0.2.2:3000/v1',
              ),
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 12),
              sendTimeout: const Duration(seconds: 12),
              contentType: Headers.jsonContentType,
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  final SessionStore _sessions;
  final Dio dio;
  Completer<Session?>? _refreshing;

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['x-request-id'] = const Uuid().v4();
    final session = await _sessions.read();
    if (session != null && options.extra['public'] != true) {
      options.headers['authorization'] = 'Bearer ${session.accessToken}';
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    if (error.response?.statusCode == 401 && request.extra['retried'] != true) {
      final session = await _refresh();
      if (session != null) {
        request.extra['retried'] = true;
        request.headers['authorization'] = 'Bearer ${session.accessToken}';
        try {
          return handler.resolve(await dio.fetch<Object?>(request));
        } on DioException catch (retryError) {
          return handler.reject(retryError);
        }
      }
    }
    handler.reject(error);
  }

  Future<Session?> _refresh() async {
    if (_refreshing != null) return _refreshing!.future;
    final completer = Completer<Session?>();
    _refreshing = completer;
    try {
      final current = await _sessions.read();
      if (current == null) {
        completer.complete(null);
        return null;
      }
      final response = await Dio(dio.options).post<Map<String, Object?>>(
        '/auth/refresh',
        data: {
          'deviceId': current.deviceId,
          'refreshToken': current.refreshToken,
        },
      );
      final data = response.data!;
      final next = current.copyWith(
        accessToken: data['accessToken']! as String,
        refreshToken: data['refreshToken']! as String,
      );
      await _sessions.write(next);
      completer.complete(next);
      return next;
    } catch (_) {
      await _sessions.clear();
      completer.complete(null);
      return null;
    } finally {
      _refreshing = null;
    }
  }

  ApiException mapError(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, Object?> &&
          data['error'] is Map<String, Object?>) {
        final body = data['error']! as Map<String, Object?>;
        return ApiException(
          body['code'] as String? ?? 'HTTP_ERROR',
          body['message'] as String? ?? '请求失败',
          statusCode: error.response?.statusCode,
          details: body['details'],
        );
      }
      return ApiException(
        'NETWORK_ERROR',
        error.type == DioExceptionType.connectionError
            ? '网络不可用，请稍后重试'
            : '请求失败，请稍后重试',
        statusCode: error.response?.statusCode,
      );
    }
    return const ApiException('UNKNOWN_ERROR', '发生未知错误');
  }
}
