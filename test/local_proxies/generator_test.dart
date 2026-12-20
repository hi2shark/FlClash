import 'dart:io';

import 'package:fl_clash/local_proxies/services/local_proxy_provider_generator.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import '../helpers/app_paths.dart';
import 'package:yaml/yaml.dart' as yaml;

class _FakePathProvider extends PathProviderPlatform {
  final String root;

  _FakePathProvider(this.root);

  @override
  Future<String?> getApplicationSupportPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => path.join(root, 'temp');

  @override
  Future<String?> getApplicationCachePath() async => path.join(root, 'cache');

  @override
  Future<String?> getDownloadsPath() async => path.join(root, 'downloads');

  @override
  Future<String?> getLibraryPath() async => root;

  @override
  Future<String?> getExternalStoragePath() async => null;

  @override
  Future<List<String>?> getExternalCachePaths() async => null;

  @override
  Future<List<String>?> getExternalStoragePaths({
    StorageDirectory? type,
  }) async => null;
}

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

Map<String, dynamic> _validNowhere3Config() {
  return {
    'name': 'Nowhere 3',
    'type': 'nowhere',
    'server': 'example.com',
    'port': 2077,
    'password': '0123456789abcdef0123456789abcdef',
    'udp': true,
  };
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
    PathProviderPlatform.instance = _FakePathProvider(homeDirectory.path);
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

  group('Nowhere normalization and validation', () {
    test('emits NW3 defaults', () {
      final map = _firstProxy(
        generator.generateYaml([
          _proxy(type: 'nowhere', config: _validNowhere3Config()),
        ]),
      );
      expect(map['net'], 'tcp');
      expect(map['morph'], isTrue);
      expect(map['cipher'], 'aes');
      expect(map['grade'], 'core');
      expect(map['udp-mode'], 'socket');
      expect(map['cwnd'], 0);
      expect(map['pin'], isEmpty);
      expect(map['sni'], isEmpty);
      expect(map['congestion-controller'], isEmpty);
      expect(map.containsKey('alpn'), isFalse);
    });

    test('preserves non-default NW3 fields and normalizes none', () {
      final config = _validNowhere3Config()
        ..addAll({
          'net': 'udp',
          'morph': false,
          'cipher': 'chacha',
          'grade': 'full',
          'udp-mode': 'target',
          'sni': 'none',
          'pin': 'none',
          'skip-cert-verify': true,
          'congestion-controller': 'reno',
          'cwnd': 32,
          'tfo': true,
          'alpn': ['nw3'],
        });
      final map = _firstProxy(
        generator.generateYaml([_proxy(type: 'nowhere', config: config)]),
      );
      expect(map['net'], 'udp');
      expect(map['morph'], isFalse);
      expect(map['cipher'], 'chacha');
      expect(map['grade'], 'full');
      expect(map['udp-mode'], 'target');
      expect(map['sni'], isEmpty);
      expect(map['pin'], isEmpty);
      expect(map['skip-cert-verify'], isTrue);
      expect(map['congestion-controller'], 'reno');
      expect(map['cwnd'], 32);
      expect(map['tfo'], isTrue);
      expect(map['alpn'], ['nw3']);
    });

    test('rejects every forbidden NW2 option', () {
      for (final key in const [
        'up',
        'down',
        'mux',
        'pool',
        'prewarm-on-start',
        'max-concurrent-dials',
        'warm-backoff-initial',
        'warm-backoff-max',
        'dial4',
        'dial6',
        'fingerprint',
        'client-fingerprint',
        'ech-opts',
        'certificate',
        'private-key',
        'smux',
      ]) {
        final config = _validNowhere3Config()..[key] = 'nw2';
        expect(
          () =>
              generator.generateYaml([_proxy(type: 'nowhere', config: config)]),
          throwsA(isA<ArgumentError>()),
          reason: key,
        );
      }
      expect(
        () => generator.generateYaml([
          _proxy(
            type: 'nowhere',
            config: _validNowhere3Config()..['alpn'] = ['nw2'],
          ),
        ]),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects invalid NW3 values', () {
      for (final entry in const [
        ('net', 'quic'),
        ('cipher', 'AES'),
        ('grade', 'light'),
        ('udp-mode', 'flow'),
        ('congestion-controller', 'vegas'),
        ('morph', 1),
        ('skip-cert-verify', 'true'),
        ('tfo', 1),
        ('cwnd', -1),
        ('password', 'secret'),
        ('pin', 'abcd'),
        ('alpn', ['h2']),
      ]) {
        final config = _validNowhere3Config()..[entry.$1] = entry.$2;
        expect(
          () =>
              generator.generateYaml([_proxy(type: 'nowhere', config: config)]),
          throwsA(isA<ArgumentError>()),
          reason: '${entry.$1}=${entry.$2}',
        );
      }
    });

    test('rejects mixed-case forbidden NW2 keys', () {
      for (final key in ['Mux', 'UP', 'Pool', 'Client-Fingerprint']) {
        final config = _validNowhere3Config()..[key] = 'nw2';
        expect(
          () =>
              generator.generateYaml([_proxy(type: 'nowhere', config: config)]),
          throwsA(isA<ArgumentError>()),
          reason: key,
        );
      }
    });
  });

  group('provider file writing', () {
    LocalProxy providerProxy(String name) {
      return _proxy(
        type: 'ss',
        name: name,
        config: {
          'name': name,
          'type': 'ss',
          'server': '127.0.0.1',
          'port': 8388,
          'cipher': 'aes-256-gcm',
          'password': 'pwd',
          'udp': true,
        },
      );
    }

    test(
      'resolves relative paths, replaces existing target and cleans temp data',
      () async {
        const providerPath = './custom/providers/local.yaml';
        final expectedPath = path.canonicalize(
          path.join(homeDirectory.path, providerPath),
        );

        final firstPath = await generator.writeProviderFile([
          providerProxy('First'),
        ], providerPath: providerPath);
        expect(firstPath, expectedPath);
        final firstContent = await File(firstPath).readAsString();
        final firstDocument = yaml.loadYaml(firstContent) as Map;
        expect(
          ((firstDocument['proxies'] as List).single as Map)['name'],
          'First',
        );

        final secondPath = await generator.writeProviderFile([
          providerProxy('Second'),
        ], providerPath: providerPath);
        expect(secondPath, expectedPath);
        final secondContent = await File(secondPath).readAsString();
        expect(secondContent, isNot(firstContent));
        final secondDocument = yaml.loadYaml(secondContent) as Map;
        expect(
          ((secondDocument['proxies'] as List).single as Map)['name'],
          'Second',
        );

        final leftovers = await File(secondPath).parent
            .list()
            .where(
              (entity) =>
                  path.basename(entity.path).startsWith('.flclash-provider-'),
            )
            .toList();
        expect(leftovers, isEmpty);
      },
    );

    test('accepts absolute paths inside the application home', () async {
      final targetPath = path.join(homeDirectory.path, 'absolute.yaml');
      final result = await generator.writeProviderFile([
        providerProxy('Absolute'),
      ], providerPath: targetPath);
      expect(result, path.canonicalize(targetPath));
      expect(await File(targetPath).exists(), isTrue);
    });

    test('rejects paths that escape or do not identify a home file', () async {
      final unsafePaths = [
        '',
        '.',
        '../outside.yaml',
        path.join(outsideDirectory.path, 'outside.yaml'),
      ];
      for (final providerPath in unsafePaths) {
        await expectLater(
          generator.writeProviderFile([
            providerProxy('Unsafe'),
          ], providerPath: providerPath),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.toString(),
              'message',
              contains('providerPath'),
            ),
          ),
          reason: providerPath,
        );
      }
      expect(
        await File(path.join(outsideDirectory.path, 'outside.yaml')).exists(),
        isFalse,
      );
    });

    test('rejects parent and target symbolic links', () async {
      if (Platform.isWindows) return;

      final linkedDirectory = Link(path.join(homeDirectory.path, 'linked'));
      await linkedDirectory.create(outsideDirectory.path);
      await expectLater(
        generator.writeProviderFile([
          providerProxy('Linked parent'),
        ], providerPath: 'linked/provider.yaml'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        await File(path.join(outsideDirectory.path, 'provider.yaml')).exists(),
        isFalse,
      );

      final outsideFile = File(path.join(outsideDirectory.path, 'target.yaml'));
      await outsideFile.writeAsString('outside');
      final targetLink = Link(path.join(homeDirectory.path, 'target.yaml'));
      await targetLink.create(outsideFile.path);
      await expectLater(
        generator.writeProviderFile([
          providerProxy('Linked target'),
        ], providerPath: 'target.yaml'),
        throwsA(isA<ArgumentError>()),
      );
      expect(await outsideFile.readAsString(), 'outside');
    });
  });
}
