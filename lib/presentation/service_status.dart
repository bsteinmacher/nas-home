import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../domain/entities/nas_service.dart';

class ServiceStatusStyle {
  final String label;
  final Color color;

  const ServiceStatusStyle(this.label, this.color);
}

ServiceStatusStyle serviceStatusStyle(NasService service) {
  if (!service.isDeployed) {
    return const ServiceStatusStyle('NOT_DEPLOYED', AppColors.textMuted);
  }
  if (service.lanOnly) {
    return const ServiceStatusStyle('LAN_ONLY', AppColors.textMuted);
  }
  if (service.isOnline) {
    return const ServiceStatusStyle('ONLINE', AppColors.terminalGreen);
  }
  return const ServiceStatusStyle('OFFLINE', AppColors.offline);
}
