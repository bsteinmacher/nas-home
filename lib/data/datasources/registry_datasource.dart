import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

abstract class RegistryDataSource {
  void cancelInFlight();
  Future<Map<String, dynamic>> getConfig(String baseUrl, String token);
  Future<Map<String, dynamic>> getUpdates(
    String baseUrl,
    String token, {
    bool force = false,
    String? container,
  });
  Future<Map<String, dynamic>> getStatus(String baseUrl, String token);
  Future<Map<String, dynamic>> updateService(
    String baseUrl,
    String token,
    String serviceName,
  );
}

class RegistryDataSourceImpl implements RegistryDataSource {
  final Dio dio;
  CancelToken _cancelToken = CancelToken();

  RegistryDataSourceImpl({required this.dio});

  static const _lookupConnectTimeout = Duration(seconds: 5);
  static const _lookupReceiveTimeout = Duration(seconds: 20);
  static const _updateConnectTimeout = Duration(seconds: 10);

  @override
  void cancelInFlight() {
    if (!_cancelToken.isCancelled) {
      _cancelToken.cancel('refresh');
    }
    _cancelToken = CancelToken();
  }

  Options _lookupOptions(String token) {
    return Options(
      headers: {'X-Registry-Token': token},
      connectTimeout: _lookupConnectTimeout,
      sendTimeout: _lookupConnectTimeout,
      receiveTimeout: _lookupReceiveTimeout,
    );
  }

  @override
  Future<Map<String, dynamic>> getConfig(String baseUrl, String token) async {
    try {
      final response = await dio.get(
        '$baseUrl/config',
        cancelToken: _cancelToken,
        options: _lookupOptions(token),
      );

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load config: ${response.statusCode}');
      }
    } on DioException {
      rethrow;
    } catch (e) {
      throw Exception('Error fetching registry config: $e');
    }
  }

  @override
  Future<Map<String, dynamic>> getUpdates(
    String baseUrl,
    String token, {
    bool force = false,
    String? container,
  }) async {
    final sw = Stopwatch()..start();
    try {
      debugPrint(
        'TIMING: [REGISTRY] GET /updates force=$force container=${container ?? "-"}',
      );
      final response = await dio.get(
        '$baseUrl/updates',
        queryParameters: {
          if (container == null) 'force': force,
          if (container != null) 'container': container,
        },
        cancelToken: _cancelToken,
        options: _lookupOptions(token),
      );
      sw.stop();
      debugPrint(
        'TIMING: [REGISTRY] /updates status=${response.statusCode} '
        'in ${sw.elapsedMilliseconds}ms force=$force container=${container ?? "-"}',
      );

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load updates: ${response.statusCode}');
      }
    } catch (e) {
      sw.stop();
      debugPrint(
        'TIMING: [REGISTRY] /updates FAILED after ${sw.elapsedMilliseconds}ms: $e',
      );
      if (e is DioException) rethrow;
      throw Exception('Error fetching updates: $e');
    }
  }

  @override
  Future<Map<String, dynamic>> getStatus(String baseUrl, String token) async {
    final sw = Stopwatch()..start();
    try {
      debugPrint('TIMING: [REGISTRY] GET /status');
      final response = await dio.get(
        '$baseUrl/status',
        cancelToken: _cancelToken,
        options: _lookupOptions(token),
      );
      sw.stop();
      debugPrint(
        'TIMING: [REGISTRY] /status status=${response.statusCode} '
        'in ${sw.elapsedMilliseconds}ms',
      );
      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      }
      throw Exception('Failed to load status: ${response.statusCode}');
    } catch (e) {
      sw.stop();
      debugPrint(
        'TIMING: [REGISTRY] /status FAILED after ${sw.elapsedMilliseconds}ms: $e',
      );
      if (e is DioException) rethrow;
      throw Exception('Error fetching registry status: $e');
    }
  }

  @override
  Future<Map<String, dynamic>> updateService(
    String baseUrl,
    String token,
    String serviceName,
  ) async {
    try {
      debugPrint(
        'DEBUG: [HTTP] POST -> $baseUrl/update/$serviceName (Timeout: 5min)',
      );
      final response = await dio.post(
        '$baseUrl/update/$serviceName',
        cancelToken: _cancelToken,
        options: Options(
          headers: {'X-Registry-Token': token},
          connectTimeout: _updateConnectTimeout,
          sendTimeout: const Duration(minutes: 5),
          receiveTimeout: const Duration(minutes: 5),
        ),
      );

      if (response.statusCode == 200) {
        debugPrint('DEBUG: [HTTP] Update Success: ${response.data}');
        return response.data as Map<String, dynamic>;
      } else {
        debugPrint(
          'DEBUG: [HTTP] Update Failed (${response.statusCode}): ${response.data}',
        );
        throw Exception('Failed to update service: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('DEBUG: [HTTP] Error during update request: $e');
      if (e is DioException) rethrow;
      throw Exception('Error updating service $serviceName: $e');
    }
  }
}
