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
