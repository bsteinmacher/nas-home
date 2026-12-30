import 'package:flutter/foundation.dart';

import '../../core/network/nas_endpoint.dart';
import '../../core/network/nas_reachability.dart';
import '../entities/nas_service.dart';
import '../repositories/nas_repository.dart';

class GetServicesStatusUseCase {
  final NasRepository repository;
  final NasReachability reachability;

  GetServicesStatusUseCase(
    this.repository, [
    this.reachability = const NasReachability(),
  ]);

  Future<List<NasService>> execute(
    String nasUrl, {
    String? registryToken,
    bool force = false,
  }) async {
    final totalSw = Stopwatch()..start();

    final catalogSw = Stopwatch()..start();
    final catalogFuture =
        registryToken != null && registryToken.isNotEmpty
            ? repository.getServicesWithUpdates(
              nasUrl,
              registryToken,
              force: force,
            )
            : repository.getServices();
    final statusFuture =
        registryToken != null && registryToken.isNotEmpty
            ? repository.getServicesReachability(nasUrl, registryToken)
            : Future<Map<String, bool>?>.value(null);

    final services = await catalogFuture;
    catalogSw.stop();
    debugPrint(
      'TIMING: [SERVICES] catalog (${services.length}) in ${catalogSw.elapsedMilliseconds}ms '
      '(registry=${registryToken != null && registryToken.isNotEmpty}, force=$force)',
    );

    final healthSw = Stopwatch()..start();
    final remoteStatus = await statusFuture;
    if (remoteStatus != null && remoteStatus.isNotEmpty) {
      final updated =
          services.map((service) {
            if (!service.isDeployed || service.port.isEmpty) {
              return service.copyWith(isOnline: false, lanOnly: false);
            }
            final online = remoteStatus[service.name] == true;
            debugPrint(
              'TIMING: [HEALTH] ${service.name} registry '
              '${online ? "ONLINE" : "OFFLINE"}',
            );
            return service.copyWith(isOnline: online, lanOnly: false);
          }).toList();
      healthSw.stop();
      totalSw.stop();
      debugPrint(
        'TIMING: [SERVICES] TOTAL ${totalSw.elapsedMilliseconds}ms '
        '(catalog=${catalogSw.elapsedMilliseconds}ms, '
        'health_registry=${healthSw.elapsedMilliseconds}ms)',
      );
      return updated;
    }

    final onLan = await reachability.isOnLan(nasUrl);
    debugPrint('TIMING: [HEALTH] onLan=$onLan');

    // Health checks em paralelo. Fora da LAN, portas internas não são
    // publicadas: sondá-las espera o timeout TCP do sistema (~127s).
    final probed =
        services.map((service) {
          if (!service.isDeployed || service.port.isEmpty) {
            debugPrint(
              'TIMING: [HEALTH] ${service.name} SKIPPED (not deployed)',
            );
            return Future.value(
              service.copyWith(isOnline: false, lanOnly: false),
            );
          }
          final publicName = NasEndpoint.publicNames[service.name];
          if (publicName == null && !onLan) {
            debugPrint(
              'TIMING: [HEALTH] ${service.name} SKIPPED (lan only on WAN)',
            );
            return Future.value(
              service.copyWith(isOnline: false, lanOnly: true),
            );
          }
          final probeSw = Stopwatch()..start();
          return repository
              .checkServiceStatus(nasUrl, service.port, publicName: publicName)
              .then((isOnline) {
                probeSw.stop();
                debugPrint(
                  'TIMING: [HEALTH] ${service.name} :${service.port} '
                  '${isOnline ? "ONLINE" : "OFFLINE"} in ${probeSw.elapsedMilliseconds}ms',
                );
                return service.copyWith(isOnline: isOnline, lanOnly: false);
              });
        }).toList();

    final updatedServices = await Future.wait(probed);
    healthSw.stop();

    totalSw.stop();
    debugPrint(
      'TIMING: [SERVICES] TOTAL ${totalSw.elapsedMilliseconds}ms '
      '(catalog=${catalogSw.elapsedMilliseconds}ms, '
      'health_parallel=${healthSw.elapsedMilliseconds}ms)',
    );

    return updatedServices;
  }
}
