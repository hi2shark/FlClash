import 'dart:convert';

import 'package:fl_clash/local_proxies/services/local_proxy_parser.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_provider_generator.dart';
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
    const key = '0123456789abcdef0123456789abcdef';
    const pin =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

    test('uses NW3 defaults', () {
      final result = parser
          .parseMany('nowhere://$key@example.com?version=nw3#NW3')
          .single;
      expect(result.error, isNull);
      expect(result.proxy!.config, {
        'name': 'NW3',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 443,
        'password': key,
        'udp': true,
        'net': 'tcp',
        'morph': true,
        'cipher': 'aes',
        'grade': 'core',
        'udp-mode': 'socket',
        'sni': '',
        'pin': '',
        'skip-cert-verify': false,
        'congestion-controller': '',
        'cwnd': 0,
      });
    });

    test('round-trips every non-default NW3 option', () {
      final result = parser
          .parseMany(
            'nowhere://$key@example.com:2077?net=udp&morph=0&cipher=chacha&'
            'grade=full&udp=target&sni=cdn.example.com&pin=$pin&insecure=1&'
            'congestion-controller=cubic&cwnd=16&tfo=1&alpn=nw3#Full',
          )
          .single;
      expect(result.error, isNull);
      expect(result.proxy!.config, {
        'name': 'Full',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 2077,
        'password': key,
        'udp': true,
        'net': 'udp',
        'morph': false,
        'cipher': 'chacha',
        'grade': 'full',
        'udp-mode': 'target',
        'sni': 'cdn.example.com',
        'pin': pin,
        'skip-cert-verify': true,
        'congestion-controller': 'cubic',
        'cwnd': 16,
        'tfo': true,
        'alpn': ['nw3'],
      });
      expect(
        const LocalProxyProviderGenerator().generateYaml([result.proxy!]),
        isNot(contains('up:')),
      );
    });

    test('normalizes none pin and sni to empty', () {
      final result = parser
          .parseMany('nowhere://$key@example.com?sni=none&pin=none')
          .single;
      expect(result.error, isNull);
      expect(result.proxy!.config['sni'], isEmpty);
      expect(result.proxy!.config['pin'], isEmpty);
    });

    test('rejects NW2 links with a localized reason code', () {
      for (final uri in [
        'nowhere://$key@example.com?alpn=nw2',
        'nowhere://$key@example.com?up=tcp&down=tcp',
        'nowhere://$key@example.com?pool=1',
        'nowhere://$key@example.com?mux=1',
        'nowhere://$key@example.com?version=nw2',
      ]) {
        final result = parser.parseMany(uri).single;
        expect(result.proxy, isNull, reason: uri);
        expect(result.errorCode, 'nowhereNw2Unsupported');
      }
    });

    test('rejects malformed NW3 values and never emits a proxy', () {
      for (final uri in [
        'nowhere://secret@example.com',
        'nowhere://${key.toUpperCase()}@example.com',
        'nowhere://$key@example.com?net=quic',
        'nowhere://$key@example.com?cipher=AES',
        'nowhere://$key@example.com?grade=light',
        'nowhere://$key@example.com?udp=flow',
        'nowhere://$key@example.com?congestion-controller=vegas',
        'nowhere://$key@example.com?pin=ABCD',
        'nowhere://$key@example.com?alpn=h2',
        'nowhere://$key@example.com?alpn=nw3&alpn=nw2',
        'nowhere://$key@example.com?cwnd=-1',
        'nowhere://$key@example.com:0',
      ]) {
        final result = parser.parseMany(uri).single;
        expect(result.proxy, isNull, reason: uri);
        expect(result.errorCode, 'nowhereInvalid');
      }
    });

    test('rejects malformed percent encoding in query values and keys', () {
      for (final uri in [
        'nowhere://$key@example.com?alpn=%',
        'nowhere://$key@example.com?version=%ZZ',
        'nowhere://$key@example.com?%ZZ=nw3',
        'nowhere://$key@example.com?%FF=nw3',
      ]) {
        final result = parser.parseMany(uri).single;
        expect(result.proxy, isNull, reason: uri);
        expect(result.errorCode, 'nowhereInvalid', reason: uri);
      }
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
