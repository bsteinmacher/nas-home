/// Um endereço só: https://nas.mattewhisper3.dedyn.io/serviço
///
/// O valor salvo pode continuar sendo um IP antigo. Nesse caso o app usa
/// esse host, que dentro de casa aponta para o NAS e na rua para o IP da
/// operadora.
class NasEndpoint {
  static const defaultDomain = 'mattewhisper3.dedyn.io';
  static const publicHost = 'nas.$defaultDomain';

  static const publicNames = <String, String>{
    'Jellyfin': 'jellyfin',
    'Seerr': 'seerr',
    'Navidrome': 'navidrome',
    'Lidarr': 'lidarr',
    'Immich': 'immich',
    'Vaultwarden': 'vault',
    'Nas Registry': 'registry',
    // Na UI este módulo aparece como MUSIC_DL e fala com o music-dl.
    'Syncthing': 'music',
  };

  static final _ipv4 = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$');

  static String domainFrom(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return defaultDomain;
    if (!value.contains('://')) value = 'http://$value';
    final host = Uri.tryParse(value)?.host ?? '';
    if (host.isEmpty || _ipv4.hasMatch(host)) return defaultDomain;
    return host;
  }

  /// Base HTTPS de um serviço. O cofre continua no nome que já existia.
  static String https(String raw, String service) {
    final domain = domainFrom(raw);
    if (service == 'vault') {
      final apex = domain == publicHost ? defaultDomain : domain;
      return 'https://vault.$apex';
    }
    final host = domain == publicHost ? domain : 'nas.$domain';
    return 'https://$host/$service';
  }

  static String lanHttp(String raw, String port) {
    final domain = domainFrom(raw);
    final host = domain == publicHost ? defaultDomain : domain;
    return 'http://$host:$port';
  }

  /// Host usado para descobrir se o DNS aponta para a LAN ou para a internet.
  static String lookupHost(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return defaultDomain;
    if (!value.contains('://')) value = 'http://$value';
    final host = Uri.tryParse(value)?.host ?? '';
    if (host.isEmpty) return defaultDomain;
    return host;
  }
}
