import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nas_home/core/network/nas_reachability.dart';

void main() {
  test('reconhece enderecos privados e de loopback', () {
    expect(
      NasReachability.isPrivateAddress(InternetAddress('192.168.1.99')),
      isTrue,
    );
    expect(
      NasReachability.isPrivateAddress(InternetAddress('10.0.0.8')),
      isTrue,
    );
    expect(
      NasReachability.isPrivateAddress(InternetAddress('172.19.0.1')),
      isTrue,
    );
    expect(
      NasReachability.isPrivateAddress(InternetAddress('127.0.0.1')),
      isTrue,
    );
  });

  test('IP publico nao e tratado como LAN', () {
    expect(
      NasReachability.isPrivateAddress(InternetAddress('177.127.120.202')),
      isFalse,
    );
  });

  test('URL com IP privado e reconhecida como LAN sem DNS', () async {
    const reachability = NasReachability();
    expect(await reachability.isOnLan('192.168.1.99'), isTrue);
    expect(await reachability.isOnLan('http://192.168.1.99'), isTrue);
  });
}
