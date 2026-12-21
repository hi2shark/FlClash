import 'dart:io';

import 'package:fl_clash/local_proxies/services/local_proxy_provider_generator.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import '../helpers/app_paths.dart';
import 'package:yaml/yaml.dart' as yaml;

LocalProxy _proxy({
  required String type,
  required Map<String, dynamic> config,
  String name = 'Test',
}) {
  return LocalProxy(
    id: 1,
    name: name,
    type: type,
    enabled: true,
    config: config,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );
}

Map _firstProxy(String yamlString) {
  final document = yaml.loadYaml(yamlString) as Map;
  return (document['proxies'] as List).first as Map;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const generator = LocalProxyProviderGenerator();
  late Directory sandbox;
  late Directory homeDirectory;
  late Directory outsideDirectory;

  setUpAll(() async {
    sandbox = await Directory.systemTemp.createTemp('flclash_generator_test_');
    homeDirectory = Directory(path.join(sandbox.path, 'home'));
    outsideDirectory = Directory(path.join(sandbox.path, 'outside'));
    await homeDirectory.create(recursive: true);
    await outsideDirectory.create(recursive: true);
    await useAppPaths(homeDirectory);
  });

  setUp(() async {
    if (await homeDirectory.exists()) {
      await homeDirectory.delete(recursive: true);
    }
    if (await outsideDirectory.exists()) {
      await outsideDirectory.delete(recursive: true);
    }
    await homeDirectory.create(recursive: true);
    await outsideDirectory.create(recursive: true);
  });

  tearDownAll(() async {
    if (await sandbox.exists()) {
      await sandbox.delete(recursive: true);
    }
  });
  group('LocalProxyProviderGenerator', () {
    test('cleans empty values and converts string port', () {
      final proxy = _proxy(
        type: 'ss',
        config: {
          'name': 'Test',
          'type': 'ss',
          'server': '127.0.0.1',
          'port': '8388',
          'cipher': 'aes-256-gcm',
          'password': 'pwd',
          'udp': true,
          'unused': '',
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final doc = yaml.loadYaml(yamlString) as Map;
      final proxies = doc['proxies'] as List;
      expect(proxies.length, 1);
      final map = proxies.first as Map;
      expect(map['port'], 8388);
      expect(map.containsKey('unused'), false);
    });

    test('emits valid anytls config', () {
      final proxy = _proxy(
        type: 'anytls',
        config: {
          'name': 'AnyTLS',
          'type': 'anytls',
          'server': 'example.com',
          'port': 443,
          'password': 'secret',
          'sni': 'cdn.example.com',
          'alpn': 'h2,h3',
          'client-fingerprint': 'chrome',
          'skip-cert-verify': true,
          'ech-opts': {'enable': true, 'config': 'echconfig'},
          'idle-session-timeout': 300,
          'udp': true,
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final doc = yaml.loadYaml(yamlString) as Map;
      final map = (doc['proxies'] as List).first as Map;
      expect(map['type'], 'anytls');
      expect(map['alpn'], ['h2', 'h3']);
      expect(map['ech-opts'], {'enable': true, 'config': 'echconfig'});
      expect(map['idle-session-timeout'], 300);
    });

    test('drops disabled ech-opts for anytls', () {
      final proxy = _proxy(
        type: 'anytls',
        config: {
          'name': 'AnyTLS',
          'type': 'anytls',
          'server': 'example.com',
          'port': 443,
          'password': 'secret',
          'ech-opts': {'enable': false, 'config': ''},
          'udp': true,
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final doc = yaml.loadYaml(yamlString) as Map;
      final map = (doc['proxies'] as List).first as Map;
      expect(map.containsKey('ech-opts'), false);
    });

    test('emits SOCKS5 provider fields and removes empty values', () {
      final proxy = _proxy(
        type: 'socks5',
        config: {
          'name': 'SOCKS5',
          'type': 'socks5',
          'server': 'socks.example.com',
          'port': 1080,
          'username': 'alice',
          'password': 'secret',
          'tls': true,
          'udp': true,
          'skip-cert-verify': true,
          'certificate': 'CERTIFICATE',
          'private-key': 'PRIVATE KEY',
          'fingerprint': '',
          'unused': '',
          'null-value': null,
          'empty-list': <String>[],
          'empty-map': <String, dynamic>{},
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final map = _firstProxy(yamlString);

      expect(map['name'], 'SOCKS5');
      expect(map['type'], 'socks5');
      expect(map['server'], 'socks.example.com');
      expect(map['port'], 1080);
      expect(map['username'], 'alice');
      expect(map['password'], 'secret');
      expect(map['tls'], isTrue);
      expect(map['udp'], isTrue);
      expect(map['skip-cert-verify'], isTrue);
      expect(map['certificate'], 'CERTIFICATE');
      expect(map['private-key'], 'PRIVATE KEY');
      expect(map.containsKey('fingerprint'), isFalse);
      expect(map.containsKey('unused'), isFalse);
      expect(map.containsKey('null-value'), isFalse);
      expect(map.containsKey('empty-list'), isFalse);
      expect(map.containsKey('empty-map'), isFalse);
    });

    test('emits SSH kebab-case fields without UDP', () {
      final proxy = _proxy(
        type: 'ssh',
        config: {
          'name': 'SSH',
          'type': 'ssh',
          'server': 'ssh.example.com',
          'port': 22,
          'username': 'root',
          'password': 'secret',
          'private-key': 'PRIVATE KEY\nBODY',
          'private-key-passphrase': 'phrase',
          'host-key': [
            'ssh-ed25519 AAAAfirst comment',
            'ssh-rsa AAAAsecond comment',
          ],
          'host-key-algorithms': ['ssh-ed25519', 'rsa-sha2-512'],
          'udp': true,
          'unused': '',
          'null-value': null,
          'empty-list': <String>[],
          'empty-map': <String, dynamic>{},
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final map = _firstProxy(yamlString);

      expect(map['name'], 'SSH');
      expect(map['type'], 'ssh');
      expect(map['server'], 'ssh.example.com');
      expect(map['port'], 22);
      expect(map['username'], 'root');
      expect(map['password'], 'secret');
      expect(map['private-key'], 'PRIVATE KEY\nBODY');
      expect(map['private-key-passphrase'], 'phrase');
      expect(map['host-key'], [
        'ssh-ed25519 AAAAfirst comment',
        'ssh-rsa AAAAsecond comment',
      ]);
      expect(map['host-key-algorithms'], ['ssh-ed25519', 'rsa-sha2-512']);
      expect(map.containsKey('udp'), isFalse);
      expect(map.containsKey('privateKey'), isFalse);
      expect(map.containsKey('privateKeyPassphrase'), isFalse);
      expect(map.containsKey('hostKey'), isFalse);
      expect(map.containsKey('hostKeyAlgorithms'), isFalse);
      expect(map.containsKey('unused'), isFalse);
      expect(map.containsKey('null-value'), isFalse);
      expect(map.containsKey('empty-list'), isFalse);
      expect(map.containsKey('empty-map'), isFalse);
    });

    test('omits explicit false UDP from SSH output', () {
      final proxy = _proxy(
        type: 'ssh',
        config: {
          'name': 'SSH',
          'type': 'ssh',
          'server': 'ssh.example.com',
          'port': 22,
          'username': 'root',
          'password': 'secret',
          'udp': false,
        },
      );

      final map = _firstProxy(generator.generateYaml([proxy]));
      expect(map.containsKey('udp'), isFalse);
    });

    test('canonicalizes SSH camelCase-only fields', () {
      final proxy = _proxy(
        type: 'ssh',
        config: {
          'name': 'Legacy SSH',
          'type': 'ssh',
          'server': 'ssh.example.com',
          'port': 22,
          'username': 'root',
          'password': 'secret',
          'privateKey': 'LEGACY PRIVATE KEY',
          'privateKeyPassphrase': 'legacy phrase',
          'hostKey': ['ssh-ed25519 LEGACY'],
          'hostKeyAlgorithms': ['ssh-ed25519'],
          'udp': false,
          'tfo': true,
          'mptcp': true,
          'interface-name': 'eth0',
          'routing-mark': 123,
          'ip-version': 'ipv4',
          'dialer-proxy': 'CHAIN',
        },
      );

      final map = _firstProxy(generator.generateYaml([proxy]));
      expect(map['private-key'], 'LEGACY PRIVATE KEY');
      expect(map['private-key-passphrase'], 'legacy phrase');
      expect(map['host-key'], ['ssh-ed25519 LEGACY']);
      expect(map['host-key-algorithms'], ['ssh-ed25519']);
      expect(map['tfo'], isTrue);
      expect(map['mptcp'], isTrue);
      expect(map['interface-name'], 'eth0');
      expect(map['routing-mark'], 123);
      expect(map['ip-version'], 'ipv4');
      expect(map['dialer-proxy'], 'CHAIN');
      expect(map.containsKey('udp'), isFalse);
      for (final key in [
        'privateKey',
        'privateKeyPassphrase',
        'hostKey',
        'hostKeyAlgorithms',
      ]) {
        expect(map.containsKey(key), isFalse, reason: key);
      }
    });

    test('prefers SSH kebab-case fields over camelCase aliases', () {
      final proxy = _proxy(
        type: 'ssh',
        config: {
          'name': 'Mixed SSH',
          'type': 'ssh',
          'server': 'ssh.example.com',
          'port': 22,
          'username': 'root',
          'password': 'secret',
          'private-key': 'CANONICAL PRIVATE KEY',
          'privateKey': 'LEGACY PRIVATE KEY',
          'private-key-passphrase': 'canonical phrase',
          'privateKeyPassphrase': 'legacy phrase',
          'host-key': ['ssh-ed25519 CANONICAL'],
          'hostKey': ['ssh-ed25519 LEGACY'],
          'host-key-algorithms': ['canonical-algorithm'],
          'hostKeyAlgorithms': ['legacy-algorithm'],
          'tfo': false,
          'dialer-proxy': 'CHAIN',
          'udp': true,
        },
      );

      final map = _firstProxy(generator.generateYaml([proxy]));
      expect(map['private-key'], 'CANONICAL PRIVATE KEY');
      expect(map['private-key-passphrase'], 'canonical phrase');
      expect(map['host-key'], ['ssh-ed25519 CANONICAL']);
      expect(map['host-key-algorithms'], ['canonical-algorithm']);
      expect(map['tfo'], isFalse);
      expect(map['dialer-proxy'], 'CHAIN');
      expect(map.containsKey('udp'), isFalse);
      for (final key in [
        'privateKey',
        'privateKeyPassphrase',
        'hostKey',
        'hostKeyAlgorithms',
      ]) {
        expect(map.containsKey(key), isFalse, reason: key);
      }
    });

    test('emits valid hysteria2 config and normalizes alpn', () {
      final proxy = _proxy(
        type: 'hysteria2',
        config: {
          'name': 'HY2',
          'type': 'hysteria2',
          'server': 'example.com',
          'port': 443,
          'password': 'secret',
          'sni': 'cdn.example.com',
          'obfs': 'salamander',
          'obfs-password': 'obfspass',
          'alpn': 'h3',
          'fingerprint': 'sha256',
          'up': '100 Mbps',
          'down': '200 Mbps',
          'skip-cert-verify': true,
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final doc = yaml.loadYaml(yamlString) as Map;
      final map = (doc['proxies'] as List).first as Map;
      expect(map['type'], 'hysteria2');
      expect(map['port'], 443);
      expect(map['alpn'], ['h3']);
      expect(map['obfs'], 'salamander');
      expect(map['up'], '100 Mbps');
      expect(map['down'], '200 Mbps');
      expect(map.containsKey('unused'), false);
    });

    test('emits easytier overlay config without server or port', () {
      final proxy = _proxy(
        type: 'easytier',
        config: {
          'name': 'EasyTier',
          'type': 'easytier',
          'network-name': 'example',
          'network-secret': 'secret',
          'peers': 'tcp://192.0.2.10:11010\n\nudp://192.0.2.11:11010',
          'udp': true,
          'server': '',
          'port': 0,
        },
      );
      final yamlString = generator.generateYaml([proxy]);
      final doc = yaml.loadYaml(yamlString) as Map;
      final map = (doc['proxies'] as List).first as Map;
      expect(map['type'], 'easytier');
      expect(map['network-name'], 'example');
      expect(map['network-secret'], 'secret');
      expect(map['peers'], [
        'tcp://192.0.2.10:11010',
        'udp://192.0.2.11:11010',
      ]);
      expect(map['udp'], isTrue);
      expect(map.containsKey('server'), isFalse);
      expect(map.containsKey('port'), isFalse);
    });

    test('filters disabled proxies', () {
      final enabled = _proxy(
        type: 'ss',
        config: {
          'name': 'Enabled',
          'type': 'ss',
          'server': '1.1.1.1',
          'port': 443,
          'cipher': 'aes-256-gcm',
          'password': 'pwd',
          'udp': true,
        },
      );
      final disabled = enabled.copyWith(enabled: false);
      final yamlString = generator.generateYaml([enabled, disabled]);
      final doc = yaml.loadYaml(yamlString) as Map;
      expect((doc['proxies'] as List).length, 1);
    });
  });
}
