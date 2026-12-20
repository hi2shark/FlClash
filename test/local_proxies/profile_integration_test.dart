import 'dart:io';

import 'package:fl_clash/common/task.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_profile_injector.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:fl_clash/models/local_proxy_provider_config.dart';
import 'package:fl_clash/models/clash_config.dart';
import 'package:fl_clash/models/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:yaml/yaml.dart' as yaml;

import '../helpers/app_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('local-profile-');
    await useAppPaths(directory);
  });

  setUp(() async {
    localProxyStore.resetForTest();
    await localProxyStore.init();
  });

  tearDownAll(() async {
    localProxyStore.resetForTest();
    await directory.delete(recursive: true);
  });

  test('profile pipeline injects local nodes into YAML and overlay', () async {
    await localProxyStore.add(
      LocalProxy(
        id: 1,
        name: 'Local',
        type: 'ss',
        config: {
          'name': 'Local',
          'type': 'ss',
          'server': 'example.com',
          'port': 443,
          'cipher': 'aes-256-gcm',
          'password': 'secret',
        },
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await localProxyStore.saveConfig(
      const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
    );
    final result = await makeRealProfileTask(
      const MakeRealProfileState(
        profilesPath: '/profiles',
        profileId: 1,
        rawConfig: {
          'proxy-groups': [
            {
              'name': 'Proxy',
              'type': 'select',
              'proxies': ['DIRECT'],
            },
          ],
          'rules': ['MATCH,DIRECT'],
        },
        realPatchConfig: PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: [],
        rules: [],
        addedRules: [],
        defaultUA: 'FlClash-Test',
        keepOverlay: true,
      ),
      inject: injectLocalProfileConfig,
    );
    final document = yaml.loadYaml(result.yaml) as Map;
    expect(document['proxy-providers']['_flclash_local']['type'], 'file');
    expect(result.overlay?['proxy-groups'], isA<List>());
    expect(result.counts.groups, 1);
    final provider = File(
      join(directory.path, 'proxy_providers', 'flclash-local.yaml'),
    );
    expect(await provider.exists(), isTrue);
  });

  test(
    'invalid enabled local node fails before a profile is emitted',
    () async {
      await localProxyStore.add(
        LocalProxy(
          id: 2,
          name: 'Invalid NW2',
          type: 'nowhere',
          config: {
            'name': 'Invalid NW2',
            'type': 'nowhere',
            'server': 'example.com',
            'port': 443,
            'password': '0123456789abcdef0123456789abcdef',
            'alpn': ['nw2'],
          },
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await localProxyStore.saveConfig(
        const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
      );
      await expectLater(
        makeRealProfileTask(
          const MakeRealProfileState(
            profilesPath: '/profiles',
            profileId: 2,
            rawConfig: {
              'proxy-groups': [
                {'name': 'Proxy', 'type': 'select'},
              ],
            },
            realPatchConfig: PatchClashConfig(),
            appendSystemDns: false,
            proxyGroups: [],
            rules: [],
            addedRules: [],
            defaultUA: 'FlClash-Test',
          ),
          inject: injectLocalProfileConfig,
        ),
        throwsA(isA<ArgumentError>()),
      );
    },
  );
}
