import 'package:flutter/foundation.dart';

import '../../core/network/nas_endpoint.dart';
import '../entities/nas_service.dart';
import '../repositories/nas_repository.dart';

class GetServicesStatusUseCase {
  final NasRepository repository;

  GetServicesStatusUseCase(this.repository);

  Future<List<NasService>> execute(
    String nasUrl, {
    String? registryToken,
    bool force = false,
  }) async {
    final totalSw = Stopwatch()..start();

    final catalogSw = Stopwatch()..start();
    List<NasService> services;
    if (registryToken != null && registryToken.isNotEmpty) {
      services = await repository.getServicesWithUpdates(
        nasUrl,
        registryToken,
        force: force,
      );
    } else {
      services = await repository.getServices();
    }
    catalogSw.stop();
    debugPrint(
      'TIMING: [SERVICES] catalog (${services.length}) in ${catalogSw.elapsedMilliseconds}ms '
      '(registry=${registryToken != null && registryToken.isNotEmpty}, force=$force)',
    );

    final healthSw = Stopwatch()..start();
    // Health checks em paralelo: em série, cada serviço offline adicionaria
    // o timeout completo (2s) ao carregamento inicial.
    final probed =
        services.map((service) {
          if (!service.isDeployed || service.port.isEmpty) {
            debugPrint(
              'TIMING: [HEALTH] ${service.name} SKIPPED (not deployed)',
            );
            return Future.value(service.copyWith(isOnline: false));
          }
          final publicName = NasEndpoint.publicNames[service.name];
          final probeSw = Stopwatch()..start();
          return repository
              .checkServiceStatus(nasUrl, service.port, publicName: publicName)
              .then((isOnline) {
                probeSw.stop();
                debugPrint(
                  'TIMING: [HEALTH] ${service.name} :${service.port} '
                  '${isOnline ? "ONLINE" : "OFFLINE"} in ${probeSw.elapsedMilliseconds}ms',
                );
                return service.copyWith(isOnline: isOnline);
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
