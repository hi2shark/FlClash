import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_profile_injector.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/local_rules/services/local_rule_store.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/actions/setup_profile.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/app_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late ProviderContainer container;
  late SetupProfileBuilder builder;

  final builderProvider = Provider(
    (ref) => SetupProfileBuilder(() => ref, () => throw StateError('No Core')),
  );

  const state = SetupState(
    profileId: null,
    profileLastUpdateDate: null,
    profileType: ProfileType.custom,
    rules: [Rule(ruleAction: RuleAction.MATCH, ruleTarget: 'DIRECT')],
    proxyGroups: [
      ProxyGroup(
        id: 1,
        name: 'Proxy',
        type: GroupType.Selector,
        proxies: ['DIRECT'],
      ),
    ],
    addedRules: [],
    script: null,
    overrides: ProfileOverrides(),
  );
  const inputs = ConfigInputs(
    patchConfig: PatchClashConfig(),
    appendSystemDns: false,
    bypassPrivateRoute: false,
    authentication: AuthenticationProps(),
    tailscale: Tailscale(),
  );

  Future<Recipe> recipe() =>
      builder.recipeOf(setupState: state, inputs: inputs);

  Future<void> addProxy({String type = 'ss'}) {
    return localProxyStore.add(
      LocalProxy(
        id: 1,
        name: 'Local',
        type: type,
        config: {
          'name': 'Local',
          'type': type,
          'server': 'example.com',
          'port': 443,
          if (type == 'ss') ...{'cipher': 'aes-256-gcm', 'password': 'secret'},
          if (type == 'nowhere') ...{
            'password': '0123456789abcdef0123456789abcdef',
            'alpn': ['nw2'],
          },
        },
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
  }

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('local-profile-');
    await useAppPaths(directory);
    globalState.packageInfo = PackageInfo(
      appName: 'FlClash',
      packageName: 'com.hi2shark.hi2nw',
      version: '0.0.0',
      buildNumber: '0',
    );
  });

  setUp(() async {
    localProxyStore.resetForTest();
    localRuleStore.resetForTest();
    final sources = Directory(await appPath.profileSourcesDirPath);
    if (await sources.exists()) await sources.delete(recursive: true);
    final provider = File(
      join(directory.path, 'proxy_providers', 'flclash-local.yaml'),
    );
    if (await provider.exists()) await provider.delete();
    for (final name in ['local_proxies.json', 'local_rules.json']) {
      final file = File(join(directory.path, name));
      if (await file.exists()) await file.delete();
    }
    await localProxyStore.init();
    await localRuleStore.init();
    container = ProviderContainer(
      overrides: [isDeveloperBuildProvider.overrideWithValue(true)],
    );
    builder = container.read(builderProvider);
  });

  tearDown(() {
    container.dispose();
    localProxyStore.resetForTest();
    localRuleStore.resetForTest();
  });

  tearDownAll(() async {
    await directory.delete(recursive: true);
  });

  test(
    'local nodes use an atomic derived source and keep the original',
    () async {
      await addProxy();
      await localProxyStore.saveConfig(
        const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
      );

      final result = await recipe();
      final original = File(
        await appPath.getProfileSourcePath(emptySourceName),
      );
      final derived = File(
        await appPath.getProfileSourcePath('${emptySourceName}_local'),
      );
      final originalDocument =
          loadPlainYaml(await original.readAsString()) as Map;
      final document = loadPlainYaml(await derived.readAsString()) as Map;

      expect(result.source, derived.path);
      expect(originalDocument.containsKey('proxy-providers'), isFalse);
      expect(document['proxy-providers']['_flclash_local']['type'], 'file');
      expect(document['proxy-groups'][0]['use'], ['_flclash_local']);
      expect(
        File(
          join(directory.path, 'proxy_providers', 'flclash-local.yaml'),
        ).existsSync(),
        isTrue,
      );
    },
  );

  test(
    'invalid enabled local node fails before a derived source is emitted',
    () async {
      await addProxy(type: 'nowhere');
      await localProxyStore.saveConfig(
        const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
      );

      await expectLater(recipe(), throwsA(isA<ArgumentError>()));
      expect(
        File(
          await appPath.getProfileSourcePath('${emptySourceName}_local'),
        ).existsSync(),
        isFalse,
      );
    },
  );

  test('inactive local proxies leave the recipe source untouched', () async {
    await addProxy();
    await localProxyStore.saveConfig(
      const LocalProxyProviderConfig(targetGroups: ['Proxy']),
    );

    final result = await recipe();
    expect(result.source, await appPath.getProfileSourcePath(emptySourceName));
    expect(
      File(
        await appPath.getProfileSourcePath('${emptySourceName}_local'),
      ).existsSync(),
      isFalse,
    );
  });

  test('profile injector adds the provider and target group use', () async {
    await addProxy();
    await localProxyStore.saveConfig(
      const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
    );

    final document = await injectLocalProfileConfig({
      'proxy-groups': [
        {'name': 'Proxy', 'type': 'select'},
      ],
    });
    expect(document['proxy-providers']['_flclash_local']['type'], 'file');
    expect(document['proxy-groups'][0]['use'], ['_flclash_local']);
  });

  test('local rules prepend after the normal recipe patch', () async {
    await addProxy();
    await localProxyStore.saveConfig(
      const LocalProxyProviderConfig(enabled: true, targetGroups: ['Proxy']),
    );
    await localRuleStore.add(
      const LocalRule(
        id: 2,
        ruleAction: RuleAction.DOMAIN,
        content: 'example.com',
        ruleTarget: 'Local',
      ),
    );
    await localRuleStore.saveConfig(const LocalRuleMixinConfig(enabled: true));

    final result = await recipe();
    final entry = result.patch.last;
    expect(entry.op, PatchOp.prepend);
    expect(entry.path, ['rules']);
    expect(entry.value, ['DOMAIN,example.com,Local']);
  });
}
