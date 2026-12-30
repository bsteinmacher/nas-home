import '../entities/nas_service.dart';
import '../entities/hardware_info.dart';

abstract class NasRepository {
  void cancelInFlight();
  Future<List<NasService>> getServices();
  Future<List<NasService>> getServicesWithUpdates(
    String baseUrl,
    String token, {
    bool force = false,
  });
  Future<NasService> refreshServiceUpdateInfo(
    String baseUrl,
    String token,
    NasService service,
  );
  Future<bool> checkServiceStatus(
    String baseUrl,
    String port, {
    String? hostHeader,
    String? publicName,
  });
  Future<Map<String, bool>?> getServicesReachability(
    String baseUrl,
    String token,
  );
  Future<HardwareInfo> getHardwareInfo(String baseUrl);
  Future<void> updateService(
    String baseUrl,
    String token,
    String serviceName, {
    String? containerName,
  });
}
