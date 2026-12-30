import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/nas_endpoint.dart';
import '../../domain/entities/nas_service.dart';
import '../../domain/entities/hardware_info.dart';
import '../../domain/nas_request_exception.dart';
import '../../domain/repositories/nas_repository.dart';
import '../datasources/registry_datasource.dart';

class NasRepositoryImpl implements NasRepository {
  final Dio dio;
  final RegistryDataSource registryDataSource;
  final SharedPreferences? preferences;

  NasRepositoryImpl(this.dio, this.registryDataSource, {this.preferences});

  @override
  void cancelInFlight() => registryDataSource.cancelInFlight();

  Future<T> _registry<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        throw const NasRequestException.cancelled();
      }
      if (_isOffline(error)) throw const NasRequestException.offline();
      rethrow;
    }
  }

  bool _isOffline(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return true;
      default:
        final text = '${error.message} ${error.error}'.toLowerCase();
        return text.contains('connection abort') ||
            text.contains('connection errored') ||
            text.contains('errno = 103');
    }
  }

  @override
  Future<List<NasService>> getServices() async {
    return _getBaseServices();
  }

  List<NasService> _getBaseServices() {
    return [
      const NasService(
        name: 'Nginx Proxy Manager',
        port: '81',
        description: 'Proxy & SSL Manager',
      ),
      const NasService(
        name: 'AdGuard Home',
        port: '8085',
        description: 'DNS Sinkhole',
      ),
      const NasService(
        name: 'Vaultwarden',
        port: '80',
        description: 'Passwords',
      ),
      const NasService(
        name: 'Jellyfin',
        port: '8096',
        description: 'Media Server',
      ),
      const NasService(
        name: 'Seerr',
        port: '5055',
        description: 'Media Requests',
      ),
      const NasService(
        name: 'Navidrome',
        port: '4533',
        description: 'Music Server',
      ),
      const NasService(
        name: 'Lidarr',
        port: '8686',
        description: 'Music Automation',
      ),
      const NasService(
        name: 'qBittorrent',
        port: '8080',
        description: 'Torrent Client',
      ),
      const NasService(
        name: 'Radarr',
        port: '7878',
        description: 'Movies Automation',
      ),
      const NasService(
        name: 'Sonarr',
        port: '8989',
        description: 'TV Shows Automation',
      ),
      const NasService(
        name: 'Prowlarr',
        port: '9696',
        description: 'Indexer Manager',
      ),
      const NasService(name: 'Bazarr', port: '6767', description: 'Subtitles'),
      const NasService(name: 'Tdarr', port: '8265', description: 'Transcoding'),
      const NasService(
        name: 'Immich',
        port: '2283',
        description: 'Photos & Videos',
      ),
      const NasService(
        name: 'Forgejo',
        port: '3001',
        description: 'Self-hosted Git',
      ),
      const NasService(
        name: 'Syncthing',
        port: '8010',
        description: 'Music Downloader',
      ),
      const NasService(
        name: 'Autobrr',
        port: '7474',
        description: 'Download Automation',
      ),
      const NasService(
        name: 'FlareSolverr',
        port: '8191',
        description: 'Proxy Solver',
      ),
      const NasService(
        name: 'Headscale',
        port: '8088',
        description: 'VPN Control Plane',
      ),
      const NasService(
        name: 'Nas Registry',
        port: '8000',
        description: 'API Discovery Service',
      ),
      const NasService(
        name: 'Nextcloud',
        port: '',
        description: 'File Cloud & Collaboration',
        isDeployed: false,
      ),
    ];
  }

  @override
  Future<List<NasService>> getServicesWithUpdates(
    String baseUrl,
    String token, {
    bool force = false,
  }) async {
    final services = _getBaseServices();
    final normalizedUrl = _registryRoot(baseUrl);
    try {
      final updates = await registryDataSource.getUpdates(
        normalizedUrl,
        token,
        force: force,
      );
      debugPrint(
        'DEBUG: [REGISTRY] Received ${updates.length} containers from backend',
      );

      return services
          .map((service) => _applyUpdateInfo(service, updates))
          .toList();
    } catch (e) {
      debugPrint('Error getting services with updates: $e');
      return services;
    }
  }

  @override
  Future<NasService> refreshServiceUpdateInfo(
    String baseUrl,
    String token,
    NasService service,
  ) async {
    final normalizedUrl = _registryRoot(baseUrl);
    final targetContainer =
        service.containerName ??
        service.name
            .toLowerCase()
            .replaceAll(' ', '')
            .replaceAll('-', '')
            .replaceAll('_', '');

    debugPrint(
      'TIMING: [REGISTRY] refresh single service=${service.name} container=$targetContainer',
    );
    final updates = await _registry(
      () => registryDataSource.getUpdates(
        normalizedUrl,
        token,
        container: targetContainer,
      ),
    );
    return _applyUpdateInfo(service, updates);
  }

  NasService _applyUpdateInfo(
    NasService service,
    Map<String, dynamic> updates,
  ) {
    final cleanServiceName = service.name
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('_', '');

    Map<String, dynamic>? updateInfo;
    String? matchedContainer;

    for (var entry in updates.entries) {
      final containerName = entry.key
          .toLowerCase()
          .replaceAll('-', '')
          .replaceAll('_', '');

      if (containerName == cleanServiceName ||
          containerName.contains(cleanServiceName) ||
          cleanServiceName.contains(containerName)) {
        updateInfo = entry.value as Map<String, dynamic>;
        matchedContainer = entry.key;
        break;
      }
    }

    if (updateInfo != null && updateInfo.isNotEmpty) {
      final available = updateInfo['update_available'] == true;
      if (available) {
        debugPrint(
          'DEBUG: [UPDATE_AVAIL] Service "${service.name}" -> Container "$matchedContainer"',
        );
      }

      return service.copyWith(
        updateAvailable: available,
        containerName: matchedContainer,
        localDigest: updateInfo['local_digest'],
        remoteDigest: updateInfo['remote_digest'],
        localVersion: updateInfo['local_version'],
        remoteLastUpdated: updateInfo['remote_last_updated'],
        imageTag: updateInfo['image_tag'],
      );
    }
    return service;
  }

  @override
  Future<void> updateService(
    String baseUrl,
    String token,
    String serviceName, {
    String? containerName,
  }) async {
    final targetContainer =
        containerName ??
        serviceName
            .toLowerCase()
            .replaceAll(' ', '')
            .replaceAll('-', '')
            .replaceAll('_', '');
    final normalizedUrl = _registryRoot(baseUrl);

    debugPrint(
      'DEBUG: [REPO] Initializing update for: $serviceName (Target Container: $targetContainer)',
    );
    await _registry(
      () => registryDataSource.updateService(
        normalizedUrl,
        token,
        targetContainer,
      ),
    );
  }

  @override
  Future<Map<String, bool>?> getServicesReachability(
    String baseUrl,
    String token,
  ) async {
    try {
      final payload = await registryDataSource.getStatus(
        _registryRoot(baseUrl),
        token,
      );
      final raw = payload['services'];
      if (raw is! Map) return null;
      return raw.map((key, value) => MapEntry(key.toString(), value == true));
    } catch (e) {
      debugPrint('TIMING: [REGISTRY] /status unavailable: $e');
      return null;
    }
  }

  @override
  Future<bool> checkServiceStatus(
    String baseUrl,
    String port, {
    String? hostHeader,
    String? publicName,
  }) async {
    final url =
        publicName == null
            ? NasEndpoint.lanHttp(baseUrl, port)
            : '${NasEndpoint.https(baseUrl, publicName)}/';
    try {
      final response = await dio.get(
        url,
        options: Options(
          validateStatus: (status) => true,
          followRedirects: false,
          maxRedirects: 0,
          connectTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          headers: hostHeader != null ? {'Host': hostHeader} : null,
        ),
      );
      return response.statusCode != null && response.statusCode! < 500;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<HardwareInfo> getHardwareInfo(String baseUrl) async {
    final apiUrl = '${NasEndpoint.https(baseUrl, 'glances')}/api/4/all';
    final headers = <String, dynamic>{};
    final user = preferences?.getString('glances_username') ?? '';
    final password = preferences?.getString('glances_password') ?? '';
    if (user.isNotEmpty) {
      headers['Authorization'] =
          'Basic ${base64Encode(utf8.encode('$user:$password'))}';
    }
    final sw = Stopwatch()..start();

    try {
      debugPrint('TIMING: [HARDWARE] GET $apiUrl');
      final response = await dio.get(
        apiUrl,
        options: Options(
          headers: headers,
          connectTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      sw.stop();
      debugPrint(
        'TIMING: [HARDWARE] status=${response.statusCode} in ${sw.elapsedMilliseconds}ms',
      );

      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;

        final cpu = data['cpu'] as Map<String, dynamic>?;
        final mem = data['mem'] as Map<String, dynamic>?;
        final sys = data['system'] as Map<String, dynamic>?;
        final fsList = data['fs'] as List<dynamic>? ?? [];
        final netList = data['network'] as List<dynamic>? ?? [];
        final sensors = data['sensors'] as List<dynamic>? ?? [];

        final rootFs = fsList.firstWhere(
          (f) => f['mnt_point'] == '/',
          orElse: () => {'used': 0, 'size': 1},
        );

        final dataFs = fsList.firstWhere(
          (f) => f['mnt_point']?.toString().contains('data') ?? false,
          orElse: () => {'used': 0, 'size': 1},
        );

        double down = 0;
        double up = 0;
        if (netList.isNotEmpty) {
          final eth = netList.firstWhere(
            (n) => n['interface_name'] == 'enp2s0',
            orElse: () => netList.first,
          );
          down = (eth['bytes_recv_rate_per_sec'] as num? ?? 0).toDouble();
          up = (eth['bytes_sent_rate_per_sec'] as num? ?? 0).toDouble();
        }

        double temp = 0;
        if (sensors.isNotEmpty) {
          final cpuTemp = sensors.firstWhere(
            (s) => s['label']?.toString().contains('Package') ?? false,
            orElse: () => sensors.first,
          );
          temp = (cpuTemp['value'] as num? ?? 0).toDouble();
        }

        // Conversão de Bytes para GB (1024^3)
        const int gb = 1024 * 1024 * 1024;
        // Conversão de Bytes para MB (1024^2)
        const int mb = 1024 * 1024;

        return HardwareInfo(
          hostname: sys?['hostname']?.toString() ?? 'unknown',
          cpuUsage: (cpu?['total'] as num? ?? 0).toDouble(),
          ramUsed: (mem?['used'] as num? ?? 0).toDouble() / gb,
          ramTotal: (mem?['total'] as num? ?? 0).toDouble() / gb,
          uptime: data['uptime']?.toString() ?? '0:00',
          temperature: temp,
          downloadSpeed: down / mb,
          uploadSpeed: up / mb,
          ssdUsed: (rootFs['used'] as num? ?? 0).toDouble() / gb,
          ssdTotal: (rootFs['size'] as num? ?? 1).toDouble() / gb,
          hddUsed: (dataFs['used'] as num? ?? 0).toDouble() / gb,
          hddTotal: (dataFs['size'] as num? ?? 1).toDouble() / gb,
        );
      } else {
        throw Exception('Failed to load hardware info: ${response.statusCode}');
      }
    } catch (e) {
      sw.stop();
      debugPrint(
        'TIMING: [HARDWARE] FAILED after ${sw.elapsedMilliseconds}ms: $e',
      );
      throw Exception('Error parsing hardware info: $e');
    }
  }

  String _registryRoot(String url) => NasEndpoint.https(url, 'registry');
}
