import 'package:flutter_test/flutter_test.dart';
import 'package:nas_home/core/network/nas_endpoint.dart';

void main() {
  test('IP antigo vira o domínio público', () {
    expect(
      NasEndpoint.https('192.168.1.99', 'glances'),
      'https://nas.mattewhisper3.dedyn.io/glances',
    );
    expect(
      NasEndpoint.https('http://192.168.1.99', 'registry'),
      'https://nas.mattewhisper3.dedyn.io/registry',
    );
  });

  test('domínio informado é o que vale dentro e fora', () {
    expect(
      NasEndpoint.https('nas.mattewhisper3.dedyn.io', 'music'),
      'https://nas.mattewhisper3.dedyn.io/music',
    );
    expect(
      NasEndpoint.https('mattewhisper3.dedyn.io', 'vault'),
      'https://vault.mattewhisper3.dedyn.io',
    );
    expect(
      NasEndpoint.lanHttp('https://mattewhisper3.dedyn.io', '81'),
      'http://mattewhisper3.dedyn.io:81',
    );
    expect(NasEndpoint.publicNames['Syncthing'], 'music');
    expect(
      NasEndpoint.lookupHost('https://nas.mattewhisper3.dedyn.io'),
      'nas.mattewhisper3.dedyn.io',
    );
  });
}
