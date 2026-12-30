import 'dart:io';

import 'nas_endpoint.dart';

/// Descobre se o hostname do NAS resolve para um endereço privado.
///
/// Em casa o AdGuard reescreve o domínio para o IP da LAN. No 5G o mesmo
/// nome aponta para o IP público, e as portas internas não estão publicadas.
class NasReachability {
  const NasReachability();

  Future<bool> isOnLan(String nasUrl) async {
    try {
      final host = NasEndpoint.lookupHost(nasUrl);
      final literal = InternetAddress.tryParse(host);
      if (literal != null) return isPrivateAddress(literal);
      final addresses = await InternetAddress.lookup(host);
      return addresses.any(isPrivateAddress);
    } catch (_) {
      return false;
    }
  }

  static bool isPrivateAddress(InternetAddress address) {
    if (address.isLoopback) return true;
    final raw = address.address;
    if (address.type == InternetAddressType.IPv4) {
      final parts = raw.split('.').map(int.parse).toList();
      if (parts.length != 4) return false;
      final a = parts[0];
      final b = parts[1];
      if (a == 10 || a == 127) return true;
      if (a == 192 && b == 168) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
      if (a == 169 && b == 254) return true;
      return false;
    }
    final normalized = raw.toLowerCase();
    return normalized.startsWith('fc') ||
        normalized.startsWith('fd') ||
        normalized.startsWith('fe80:');
  }
}
