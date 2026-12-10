import 'dart:convert';

import 'package:fl_clash/local_proxies/services/local_proxy_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = LocalProxyParser();

  group('ss:// URI parsing', () {
    test('parses ss://BASE64(method:password@server:port)#name', () {
      const uri =
          'ss://YWVzLTI1Ni1nY206cGFzc3dvcmQxMjM=@192.168.1.1:8388#Local%20SS';
      final results = parser.parseMany(uri);
      expect(results.length, 1);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'ss');
      expect(proxy.name, 'Local SS');
      expect(proxy.config['server'], '192.168.1.1');
      expect(proxy.config['port'], 8388);
      expect(proxy.config['cipher'], 'aes-256-gcm');
      expect(proxy.config['password'], 'password123');
      expect(proxy.config['udp'], true);
    });

    test('parses ss://BASE64(userinfo)@server:port', () {
      const uri = 'ss://YWVzLTEyOC1nY206cHdk@example.com:443';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['cipher'], 'aes-128-gcm');
      expect(proxy.config['password'], 'pwd');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
    });

    test('reports invalid SS without password', () {
      const uri = 'ss://YWVzLTI1Ni1nY20=@example.com:443';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNotNull);
    });
  });

  group('vless:// URI parsing', () {
    test('parses vless with tls and sni', () {
      const uri =
          'vless://uuid-123@example.com:443?security=tls&sni=cdn.example.com#VLESS%20Node';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'vless');
      expect(proxy.name, 'VLESS Node');
      expect(proxy.config['uuid'], 'uuid-123');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['tls'], true);
      expect(proxy.config['servername'], 'cdn.example.com');
      expect(proxy.config['network'], 'tcp');
      expect(proxy.config['udp'], true);
    });

    test('parses vless ws transport with path and host', () {
      const uri =
          'vless://uuid@example.com:443?type=ws&security=tls&sni=cdn.example.com&host=cdn.example.com&path=%2Fws&fp=chrome#WS';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      expect(results.first.warnings, isEmpty);
      final proxy = results.first.proxy!;
      expect(proxy.config['network'], 'ws');
      expect(proxy.config['tls'], true);
      expect(proxy.config['client-fingerprint'], 'chrome');
      final wsOpts = proxy.config['ws-opts'] as Map;
      expect(wsOpts['path'], '/ws');
      expect((wsOpts['headers'] as Map)['Host'], 'cdn.example.com');
    });

    test('parses vless reality with grpc', () {
      const uri =
          'vless://uuid@example.com:443?type=grpc&security=reality&sni=www.example.com&pbk=publickey&sid=abcd&serviceName=GunService&flow=xtls-rprx-vision#Reality';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      expect(results.first.warnings, isEmpty);
      final proxy = results.first.proxy!;
      expect(proxy.config['network'], 'grpc');
      expect(proxy.config['tls'], true);
      expect(proxy.config['flow'], 'xtls-rprx-vision');
      expect(proxy.config['reality-opts'], {
        'public-key': 'publickey',
        'short-id': 'abcd',
      });
      expect(proxy.config['grpc-opts'], {'grpc-service-name': 'GunService'});
    });

    test('parses vless xhttp transport', () {
      const uri =
          'vless://uuid@example.com:443?type=xhttp&security=tls&path=%2Fxh&host=cdn.example.com&mode=auto#XHTTP';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['network'], 'xhttp');
      expect(proxy.config['xhttp-opts'], {
        'path': '/xh',
        'host': 'cdn.example.com',
        'mode': 'auto',
      });
    });
  });

  group('trojan:// URI parsing', () {
    test('parses trojan with tls and allowInsecure', () {
      const uri =
          'trojan://pwd123@example.com:443?sni=cdn.example.com&allowInsecure=1#Trojan';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'trojan');
      expect(proxy.name, 'Trojan');
      expect(proxy.config['password'], 'pwd123');
      expect(proxy.config['sni'], 'cdn.example.com');
      expect(proxy.config['skip-cert-verify'], true);
      expect(proxy.config['udp'], true);
      expect(proxy.config['network'], 'tcp');
    });

    test('parses trojan ws transport', () {
      const uri =
          'trojan://pwd@example.com:443?type=ws&sni=cdn.example.com&host=cdn.example.com&path=%2Ftrojan&fp=chrome#TWS';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      expect(results.first.warnings, isEmpty);
      final proxy = results.first.proxy!;
      expect(proxy.config['network'], 'ws');
      expect(proxy.config['client-fingerprint'], 'chrome');
      final wsOpts = proxy.config['ws-opts'] as Map;
      expect(wsOpts['path'], '/trojan');
      expect((wsOpts['headers'] as Map)['Host'], 'cdn.example.com');
    });
  });

  group('anytls:// URI parsing', () {
    test('parses anytls with password, sni and fingerprint', () {
      const uri =
          'anytls://user:pass123@example.com:443?sni=cdn.example.com&hpkp=chrome&insecure=1#AnyTLS%20Node';
      final results = parser.parseMany(uri);
      expect(results.length, 1);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'anytls');
      expect(proxy.name, 'AnyTLS Node');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['password'], 'pass123');
      expect(proxy.config['sni'], 'cdn.example.com');
      expect(proxy.config['fingerprint'], 'chrome');
      expect(proxy.config['skip-cert-verify'], true);
      expect(proxy.config['udp'], true);
    });

    test('parses anytls without port using default 443', () {
      const uri = 'anytls://secret@example.com#Name';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['port'], 443);
      expect(proxy.config['password'], 'secret');
    });

    test('parses anytls alpn and ech', () {
      const uri =
          'anytls://secret@example.com:8443?alpn=h2,h3&ech=echconfig123';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['alpn'], ['h2', 'h3']);
      expect(proxy.config['ech-opts'], {
        'enable': true,
        'config': 'echconfig123',
      });
    });

    test('reports anytls without password', () {
      const uri = 'anytls://example.com:443#Name';
      final results = parser.parseMany(uri);
      expect(results.first.proxy, isNull);
      expect(results.first.error, isNotNull);
    });
  });

  group('nowhere:// URI parsing', () {
    test('parses nowhere into canonical password config', () {
      const uri =
          'nowhere://secretkey@example.com:2077?up=tcp&down=tcp&sni=cdn.example.com&alpn=nw2&pool=3&insecure=1&fp=chrome#Nowhere';
      final results = parser.parseMany(uri);
      expect(results.length, 1);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'nowhere');
      expect(proxy.name, 'Nowhere');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 2077);
      expect(proxy.config['password'], 'secretkey');
      expect(proxy.config.containsKey('key'), isFalse);
      expect(proxy.config['up'], 'tcp');
      expect(proxy.config['down'], 'tcp');
      expect(proxy.config['network'], 'tcp');
      expect(proxy.config['sni'], 'cdn.example.com');
      expect(proxy.config['alpn'], ['nw2']);
      expect(proxy.config['pool'], 3);
      expect(proxy.config['skip-cert-verify'], true);
      expect(proxy.config['fingerprint'], 'chrome');
      expect(proxy.config['udp'], true);
    });

    test('rejects duplicate ALPN query parameters', () {
      const uri =
          'nowhere://sec+ret%3Akey@example.com:443?up=tcp&up=udp&down=tcp&down=udp&alpn=nw2&alpn=ignored&sni=cdn%2Bedge.example&pool=2&pool=8#NW';
      final result = parser.parseMany(uri).single;

      expect(result.proxy, isNull);
      expect(result.error, contains('ALPN'));
    });

    test('parses nowhere without carriers defaulting to udp', () {
      const uri = 'nowhere://key@example.com#NW';
      final result = parser.parseMany(uri).single;
      expect(result.error, isNull);
      expect(result.warnings, isEmpty);
      final proxy = result.proxy!;
      expect(proxy.config['up'], 'udp');
      expect(proxy.config['down'], 'udp');
      expect(proxy.config['port'], 443);
      expect(proxy.config['alpn'], ['nw2']);
    });

    test('ignores legacy network alias and validates NW3 net', () {
      final netNonHexResult = parser
          .parseMany('nowhere://key@example.com?net=tcp&network=udp')
          .single;
      expect(netNonHexResult.proxy, isNull);
      expect(netNonHexResult.error, contains('32 lowercase hex'));

      final networkResult = parser
          .parseMany('nowhere://key@example.com?network=tcp')
          .single;
      expect(networkResult.error, isNull);
      expect(networkResult.proxy!.config['up'], 'udp');
      expect(networkResult.proxy!.config['down'], 'udp');
      expect(networkResult.warnings, isEmpty);
    });

    test('rejects literal password component but accepts encoded colon', () {
      final passwordComponent = parser
          .parseMany('nowhere://user:pass@example.com:443#NW')
          .single;
      expect(passwordComponent.proxy, isNull);
      expect(passwordComponent.error, contains('password component'));

      final encodedColon = parser
          .parseMany('nowhere://user%3Apass@example.com:443#NW')
          .single;
      expect(encodedColon.error, isNull);
      expect(encodedColon.proxy!.config['password'], 'user:pass');
    });

    test('requires paired, lowercase, valid carriers', () {
      for (final uri in [
        'nowhere://key@example.com:443?up=tcp',
        'nowhere://key@example.com:443?up=TCP&down=tcp',
        'nowhere://key@example.com:443?up=icmp&down=udp',
      ]) {
        final result = parser.parseMany(uri).single;
        expect(result.proxy, isNull, reason: uri);
        expect(result.error, isNotNull, reason: uri);
      }
    });

    test('normalizes pool with Mihomo-compatible warnings', () {
      final kept = parser
          .parseMany('nowhere://key@example.com?up=tcp&down=tcp&pool=12')
          .single;
      expect(kept.error, isNull);
      expect(kept.proxy!.config['pool'], 12);
      expect(kept.warnings, isEmpty);

      final clamped = parser
          .parseMany('nowhere://key@example.com?up=tcp&down=tcp&pool=300')
          .single;
      expect(clamped.error, isNull);
      expect(clamped.proxy!.config['pool'], 256);
      expect(clamped.warnings.single, contains('using 256'));

      for (final value in ['-1', 'invalid']) {
        final result = parser
            .parseMany('nowhere://key@example.com?up=tcp&down=tcp&pool=$value')
            .single;
        expect(result.error, isNull);
        expect(result.proxy!.config.containsKey('pool'), isFalse);
        expect(result.warnings, isNotEmpty);
      }

      final ignored = parser
          .parseMany('nowhere://key@example.com?pool=3')
          .single;
      expect(ignored.error, isNull);
      expect(ignored.proxy!.config.containsKey('pool'), isFalse);
      expect(ignored.warnings.single, contains('tcp/tcp'));

      final explicitZero = parser
          .parseMany('nowhere://key@example.com?pool=0')
          .single;
      expect(explicitZero.error, isNull);
      expect(explicitZero.proxy!.config.containsKey('pool'), isFalse);
      expect(explicitZero.warnings, isEmpty);
    });

    test('rejects mix carriers', () {
      final mix = parser
          .parseMany(
            'nowhere://key@example.com:2077?up=mix&down=mix&mux=1&pin=abcd#NW',
          )
          .single;
      expect(mix.proxy, isNull);
      expect(mix.error, contains('carrier'));

      final invalidMux = parser
          .parseMany('nowhere://key@example.com?up=tcp&down=tcp&mux=2')
          .single;
      expect(invalidMux.proxy, isNull);
      expect(invalidMux.error, contains('mux'));
    });

    test('parses tcp carriers with mux and pin', () {
      final muxPin = parser
          .parseMany(
            'nowhere://key@example.com:2077?up=tcp&down=tcp&mux=1&pin=abcd#NW',
          )
          .single;
      expect(muxPin.error, isNull);
      expect(muxPin.proxy!.config['up'], 'tcp');
      expect(muxPin.proxy!.config['down'], 'tcp');
      expect(muxPin.proxy!.config['mux'], 1);
      expect(muxPin.proxy!.config['pin'], 'abcd');
      expect(muxPin.proxy!.config.containsKey('pool'), isFalse);

      final canonicalized = parser
          .parseMany('nowhere://key@example.com?up=udp&down=udp&mux=1')
          .single;
      expect(canonicalized.error, isNull);
      expect(canonicalized.proxy!.config.containsKey('mux'), isFalse);
      expect(canonicalized.warnings.single, contains('canonicalized'));

      final muxPoolIgnored = parser
          .parseMany('nowhere://key@example.com?up=tcp&down=tcp&mux=1&pool=5')
          .single;
      expect(muxPoolIgnored.error, isNull);
      expect(muxPoolIgnored.proxy!.config['mux'], 1);
      expect(muxPoolIgnored.proxy!.config.containsKey('pool'), isFalse);
      expect(muxPoolIgnored.warnings.single, contains('dedicated tcp/tcp'));
    });

    test('accepts nw2 or nw3 ALPN and rejects unsupported values', () {
      for (final alpn in ['h2', 'h2+draft']) {
        final result = parser
            .parseMany('nowhere://key@example.com?alpn=$alpn')
            .single;
        expect(result.proxy, isNull, reason: alpn);
        expect(result.error, contains('nw2'), reason: alpn);
      }

      final explicitNw2 = parser
          .parseMany('nowhere://key@example.com?alpn=nw2')
          .single;
      expect(explicitNw2.error, isNull);
      expect(explicitNw2.proxy!.config['alpn'], ['nw2']);

      const hexKey = '0123456789abcdef0123456789abcdef';
      final explicitNw3 = parser
          .parseMany('nowhere://$hexKey@example.com?alpn=nw3')
          .single;
      expect(explicitNw3.error, isNull);
      expect(explicitNw3.proxy!.config['alpn'], ['nw3']);
      expect(explicitNw3.proxy!.config['net'], 'tcp');

      final nw3BadKey = parser
          .parseMany('nowhere://key@example.com?alpn=nw3')
          .single;
      expect(nw3BadKey.proxy, isNull);
      expect(nw3BadKey.error, contains('32 lowercase hex'));
    });

    test(
      'parses Nowhere 3.6.1 share links with net, grade, cipher, morph, pin, and udp',
      () {
        const hexKey = '0123456789abcdef0123456789abcdef';
        const pin =
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

        final full = parser
            .parseMany(
              'nowhere://$hexKey@example.com:2077?net=udp&grade=core&cipher=aes&morph=1&sni=cdn.example.com&pin=$pin&insecure=1#NW3%20Node',
            )
            .single;
        expect(full.error, isNull);
        final config = full.proxy!.config;
        expect(full.proxy!.name, 'NW3 Node');
        expect(config['password'], hexKey);
        expect(config.containsKey('alpn'), isFalse);
        expect(config['net'], 'udp');
        expect(config['grade'], 'core');
        expect(config['cipher'], 'aes');
        expect(config['morph'], isTrue);
        expect(config['sni'], 'cdn.example.com');
        expect(config['pin'], pin);
        expect(config['skip-cert-verify'], isTrue);
        expect(config.containsKey('up'), isFalse);
        expect(config.containsKey('down'), isFalse);

        final autoDetected = parser
            .parseMany(
              'nowhere://$hexKey@example.com:2077?grade=full&cipher=chacha#AutoNW3',
            )
            .single;
        expect(autoDetected.error, isNull);
        expect(autoDetected.proxy!.config.containsKey('alpn'), isFalse);
        expect(autoDetected.proxy!.config['net'], 'tcp');
        expect(autoDetected.proxy!.config['grade'], 'full');
        expect(autoDetected.proxy!.config['cipher'], 'chacha');

        final gradeOnly = parser
            .parseMany('nowhere://$hexKey@example.com:2077?grade=core#GradeNW3')
            .single;
        expect(gradeOnly.error, isNull);
        expect(gradeOnly.proxy!.config['net'], 'tcp');
        expect(gradeOnly.proxy!.config['grade'], 'core');

        final morphZero = parser
            .parseMany('nowhere://$hexKey@example.com:2077?morph=0#MorphOff')
            .single;
        expect(morphZero.error, isNull);
        expect(morphZero.proxy!.config['morph'], isFalse);

        final legacy350 = parser
            .parseMany(
              'nowhere://$hexKey@example.com:2077?grade=full&cipher=chacha&udp=target#Legacy350',
            )
            .single;
        expect(legacy350.error, isNull);
        expect(legacy350.proxy!.config['grade'], 'full');
        expect(legacy350.proxy!.config['cipher'], 'chacha');
        expect(legacy350.proxy!.config['udp-mode'], 'target');

        final socketMode = parser
            .parseMany(
              'nowhere://$hexKey@example.com:2077?udp=socket#SocketUDP',
            )
            .single;
        expect(socketMode.error, isNull);
        expect(socketMode.proxy!.config['net'], 'tcp');
        expect(socketMode.proxy!.config['udp-mode'], 'socket');
        expect(socketMode.proxy!.config.containsKey('grade'), isFalse);
      },
    );

    test('rejects invalid Nowhere 3 parameters and NW2/NW3 mixes', () {
      const hexKey = '0123456789abcdef0123456789abcdef';
      for (final uri in [
        'nowhere://$hexKey@example.com?net=quic',
        'nowhere://$hexKey@example.com?net=TCP',
        'nowhere://$hexKey@example.com?grade=CORE',
        'nowhere://$hexKey@example.com?grade=light',
        'nowhere://$hexKey@example.com?grade=',
        'nowhere://$hexKey@example.com?cipher=AES',
        'nowhere://$hexKey@example.com?cipher=aes-128-ctr',
        'nowhere://$hexKey@example.com?udp=SOCKET',
        'nowhere://$hexKey@example.com?udp=full',
        'nowhere://$hexKey@example.com?udp=',
        'nowhere://$hexKey@example.com?alpn=nw2&udp=target',
        'nowhere://$hexKey@example.com?up=tcp&down=tcp&udp=target',
        'nowhere://$hexKey@example.com?pin=abcd',
        'nowhere://$hexKey@example.com?alpn=nw2&grade=core',
        'nowhere://$hexKey@example.com?alpn=nw2&cipher=aes',
        'nowhere://$hexKey@example.com?alpn=nw2&net=tcp',
        'nowhere://$hexKey@example.com?alpn=nw3&up=tcp&down=tcp',
        'nowhere://$hexKey@example.com?alpn=nw3&pool=2',
        'nowhere://$hexKey@example.com?alpn=nw3&mux=1',
        'nowhere://$hexKey@example.com?alpn=nw3&fp=chrome',
      ]) {
        final result = parser.parseMany(uri).single;
        expect(result.proxy, isNull, reason: uri);
        expect(result.error, isNotNull, reason: uri);
      }
    });

    test('enforces decoded UTF-8 byte limits for the key', () {
      final key255 = List.filled(255, 'k').join();
      final accepted = parser.parseMany('nowhere://$key255@example.com').single;
      expect(accepted.error, isNull);
      expect(accepted.proxy!.config['password'], key255);

      final tooLongKey = List.filled(256, 'k').join();
      final result = parser
          .parseMany('nowhere://$tooLongKey@example.com')
          .single;
      expect(result.proxy, isNull);
      expect(result.error, contains('255 UTF-8 bytes'));

      final legacy = parser
          .parseMany(
            'nowhere://key@example.com?spec=${List.filled(256, 's').join()}',
          )
          .single;
      expect(legacy.error, isNull);
      expect(legacy.proxy, isNotNull);
      expect(legacy.proxy!.config.containsKey('spec'), isFalse);
    });

    test('parses morph and rejects invalid morph or ALPN', () {
      final enabled = parser
          .parseMany('nowhere://key@example.com:2077?morph=1#NW')
          .single;
      expect(enabled.error, isNull);
      expect(enabled.proxy!.config['morph'], isTrue);

      final disabled = parser
          .parseMany('nowhere://key@example.com:2077?morph=0#NW')
          .single;
      expect(disabled.error, isNull);
      expect(disabled.proxy!.config.containsKey('morph'), isFalse);

      final omitted = parser.parseMany('nowhere://key@example.com#NW').single;
      expect(omitted.error, isNull);
      expect(omitted.proxy!.config.containsKey('morph'), isFalse);

      final invalidMorph = parser
          .parseMany('nowhere://key@example.com?morph=2')
          .single;
      expect(invalidMorph.proxy, isNull);
      expect(invalidMorph.error, contains('morph'));

      final commaAlpn = parser
          .parseMany('nowhere://key@example.com?alpn=nw2,h3')
          .single;
      expect(commaAlpn.proxy, isNull);
      expect(commaAlpn.error, contains('ALPN'));

      final emptyAlpn = parser
          .parseMany('nowhere://key@example.com?alpn=')
          .single;
      expect(emptyAlpn.proxy, isNull);
      expect(emptyAlpn.error, contains('ALPN'));

      final plusAlpn = parser
          .parseMany(
            'nowhere://sec+ret%3Akey@example.com:443?up=tcp&down=tcp&alpn=nw2&sni=cdn%2Bedge.example&pool=2#NW',
          )
          .single;
      expect(plusAlpn.error, isNull);
      expect(plusAlpn.proxy!.config['password'], 'sec+ret:key');
      expect(plusAlpn.proxy!.config['alpn'], ['nw2']);
      expect(plusAlpn.proxy!.config['sni'], 'cdn+edge.example');
      expect(plusAlpn.proxy!.config['pool'], 2);
    });
  });

  group('vmess:// URI parsing', () {
    test('parses V2RayN base64 JSON link', () {
      final json = jsonEncode({
        'ps': 'VMess Node',
        'add': 'example.com',
        'port': '443',
        'id': 'uuid-123',
        'aid': '0',
        'net': 'ws',
        'type': 'none',
        'host': 'cdn.example.com',
        'path': '/path?ed=2048',
        'tls': 'tls',
        'sni': 'sni.example.com',
        'alpn': 'h2,http/1.1',
      });
      final b64 = base64UrlEncode(utf8.encode(json));
      final uri = 'vmess://$b64';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'vmess');
      expect(proxy.name, 'VMess Node');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['uuid'], 'uuid-123');
      expect(proxy.config['tls'], true);
      expect(proxy.config['servername'], 'sni.example.com');
      expect(proxy.config['network'], 'ws');
      expect(proxy.config['alpn'], ['h2', 'http/1.1']);
      expect(proxy.config['ws-opts'], isA<Map>());
    });

    test('parses Xray VMessAEAD URI', () {
      const uri =
          'vmess://uuid-123@example.com:443?security=tls&type=ws&host=cdn.example.com&path=/ws&sni=sni.example.com#XrayVMess';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['uuid'], 'uuid-123');
      expect(proxy.config['tls'], true);
      expect(proxy.config['servername'], 'sni.example.com');
      expect(proxy.config['network'], 'ws');
      expect(proxy.config['client-fingerprint'], 'chrome');
    });
  });

  group('ssr:// URI parsing', () {
    test('parses ssr link', () {
      final inner =
          'example.com:8388:auth_aes128_md5:aes-256-cfb:http_simple:${_urlSafeBase64('pass123')}/?obfsparam=${_urlSafeBase64('obfs')}&protoparam=${_urlSafeBase64('proto')}&remarks=${_urlSafeBase64('SSR Node')}';
      final uri = 'ssr://${_urlSafeBase64(inner)}';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'ssr');
      expect(proxy.name, 'SSR Node');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], '8388');
      expect(proxy.config['cipher'], 'aes-256-cfb');
      expect(proxy.config['password'], 'pass123');
      expect(proxy.config['protocol'], 'auth_aes128_md5');
      expect(proxy.config['obfs'], 'http_simple');
      expect(proxy.config['obfs-param'], 'obfs');
      expect(proxy.config['protocol-param'], 'proto');
    });
  });

  group('hysteria:// URI parsing', () {
    test('parses hysteria link', () {
      const uri =
          'hysteria://example.com:443?peer=sni.example.com&auth=token&up=100&down=200&insecure=1&alpn=h3#Hysteria';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'hysteria');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['sni'], 'sni.example.com');
      expect(proxy.config['auth_str'], 'token');
      expect(proxy.config['up'], '100');
      expect(proxy.config['down'], '200');
      expect(proxy.config['skip-cert-verify'], true);
      expect(proxy.config['alpn'], ['h3']);
    });
  });

  group('hysteria2:// / hy2:// URI parsing', () {
    test('parses hysteria2 link', () {
      const uri =
          'hysteria2://password@example.com:443?sni=sni.example.com&obfs=salamander&obfs-password=obfspass&insecure=1&alpn=h3&pinSHA256=sha256#HY2';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'hysteria2');
      expect(proxy.config['password'], 'password');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['sni'], 'sni.example.com');
      expect(proxy.config['obfs'], 'salamander');
      expect(proxy.config['obfs-password'], 'obfspass');
      expect(proxy.config['fingerprint'], 'sha256');
      expect(proxy.config['skip-cert-verify'], true);
      expect(proxy.config['alpn'], ['h3']);
    });

    test('parses hy2 alias', () {
      const uri = 'hy2://pass@example.com#Alias';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      expect(results.first.proxy!.type, 'hysteria2');
    });
  });

  group('tuic:// URI parsing', () {
    test('parses TUIC v5 uuid:password link', () {
      const uri =
          'tuic://uuid-123:password@example.com:443?congestion_control=bbr&sni=sni.example.com&alpn=h3&udp_relay_mode=native#TUIC';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'tuic');
      expect(proxy.config['uuid'], 'uuid-123');
      expect(proxy.config['password'], 'password');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['congestion-controller'], 'bbr');
      expect(proxy.config['sni'], 'sni.example.com');
      expect(proxy.config['alpn'], ['h3']);
      expect(proxy.config['udp-relay-mode'], 'native');
    });

    test('parses TUIC v4 token link', () {
      const uri = 'tuic://token@example.com:443#TUIC4';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.config['token'], 'token');
      expect(proxy.config.containsKey('uuid'), false);
    });
  });

  group('socks5:// / http:// / https:// URI parsing', () {
    test('parses socks5 with base64 userinfo', () {
      final userInfo = base64Encode(utf8.encode('user:pass'));
      final uri = 'socks5://$userInfo@example.com:1080#SOCKS';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'socks5');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 1080);
      expect(proxy.config['username'], 'user');
      expect(proxy.config['password'], 'pass');
    });

    test('parses http with plain userinfo', () {
      const uri = 'http://user:pass@example.com:8080#HTTP';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'http');
      expect(proxy.config['username'], 'user');
      expect(proxy.config['password'], 'pass');
    });

    test('parses https with tls flag', () {
      const uri = 'https://example.com:8443#HTTPS';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'http');
      expect(proxy.config['tls'], true);
    });
  });

  group('mierus:// URI parsing', () {
    test('parses mierus link', () {
      const uri =
          'mierus://user:pass@example.com?port=443&protocol=TCP&multiplexing=1&handshake-mode=paranoid&traffic-pattern=random#Mieru';
      final results = parser.parseMany(uri);
      expect(results.first.error, isNull);
      final proxy = results.first.proxy!;
      expect(proxy.type, 'mieru');
      expect(proxy.config['server'], 'example.com');
      expect(proxy.config['port'], 443);
      expect(proxy.config['transport'], 'TCP');
      expect(proxy.config['username'], 'user');
      expect(proxy.config['password'], 'pass');
      expect(proxy.config['multiplexing'], '1');
    });
  });

  group('multi-line and partial import', () {
    test('good nodes imported and bad node reported', () {
      const text = '''
ss://YWVzLTI1Ni1nY206cGFzc0AxLjIuMy40OjEyMzQ=#Good
invalid://example.com
ss://bad#Bad
''';
      final results = parser.parseMany(text);
      expect(results.length, 3);
      expect(results[0].proxy, isNotNull);
      expect(results[1].proxy, isNull);
      expect(results[2].proxy, isNull);
    });
  });
}

String _urlSafeBase64(String input) {
  return base64UrlEncode(utf8.encode(input));
}
