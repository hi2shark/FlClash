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
}
