import 'package:fl_clash/local_proxies/services/local_proxy_config_injector.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_provider_generator.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/local_rules/services/local_rule_config_injector.dart';
import 'package:fl_clash/local_rules/services/local_rule_store.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:fl_clash/models/local_proxy_provider_config.dart';
import 'package:fl_clash/models/local_rule.dart';
import 'package:fl_clash/models/local_rule_mixin_config.dart';
import 'package:flutter/foundation.dart';

typedef _InjectionInput = ({
  Map<String, dynamic> config,
  LocalProxyProviderConfig proxyConfig,
  List<LocalProxy> proxies,
  LocalRuleMixinConfig ruleConfig,
  List<LocalRule> rules,
  bool proxyMixinActive,
  List<String> localNodeNames,
});

typedef _InjectionResult = ({
  Map<String, dynamic> config,
  String? providerYaml,
});

Future<Map<String, dynamic>> injectLocalProfileConfig(
  Map<String, dynamic> config,
) async {
  await localProxyStore.init();
  await localRuleStore.init();
  final result =
      await compute<_InjectionInput, _InjectionResult>(_injectInIsolate, (
        config: config,
        proxyConfig: localProxyStore.config,
        proxies: localProxyStore.proxies,
        ruleConfig: localRuleStore.config,
        rules: localRuleStore.rules,
        proxyMixinActive:
            localProxyStore.config.enabled &&
            localProxyStore.config.targetGroups.isNotEmpty,
        localNodeNames: localProxyStore.proxies
            .where((proxy) => proxy.enabled && proxy.name.isNotEmpty)
            .map((proxy) => proxy.name)
            .toList(),
      ));
  final providerYaml = result.providerYaml;
  if (providerYaml != null) {
    await localProxyProviderGenerator.writeProviderYaml(
      providerYaml,
      providerPath: localProxyStore.config.providerPath,
      validate: false,
    );
  }
  return result.config;
}

_InjectionResult _injectInIsolate(_InjectionInput input) {
  final config = input.config;
  String? providerYaml;
  final proxyConfig = input.proxyConfig;
  if (proxyConfig.enabled && proxyConfig.targetGroups.isNotEmpty) {
    final proxies = input.proxies.where((proxy) => proxy.enabled).toList();
    if (proxies.isNotEmpty) {
      final result = const LocalProxyConfigInjector().build(
        rawConfig: config,
        config: proxyConfig,
        proxies: proxies,
      );
      providerYaml = result.providerYaml;
      localProxyProviderGenerator.validateGeneratedYaml(providerYaml!);
    }
  }
  if (input.ruleConfig.enabled) {
    const LocalRuleConfigInjector().build(
      rawConfig: config,
      rules: input.rules.where((rule) => rule.enabled).toList(),
      localProxyMixinActive: input.proxyMixinActive,
      localNodeNames: input.localNodeNames,
    );
  }
  return (config: config, providerYaml: providerYaml);
}
