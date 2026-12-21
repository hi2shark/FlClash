import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_config_injector.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_provider_generator.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/local_rules/services/local_rule_config_injector.dart';
import 'package:fl_clash/local_rules/services/local_rule_store.dart';
import 'package:fl_clash/models/custom_profile_issues.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// A recipe and what the Core read it to make; [digest] is null when the
/// preview was refused, which the apply then reports.
typedef BuiltProfile = ({Recipe recipe, String? digest, ConfigCounts counts});

typedef _LocalProxySourceInput = ({
  List<int> source,
  LocalProxyProviderConfig config,
  List<LocalProxy> proxies,
});

typedef _LocalProxySourceResult = ({String source, String providerYaml});

typedef _LocalRuleRecipeInput = ({
  List<int> source,
  List<LocalRule> rules,
  bool proxyMixinActive,
  List<String> localNodeNames,
});

class SetupProfileBuilder {
  SetupProfileBuilder(this._readRef, this._core);

  final Ref Function() _readRef;
  final CoreController Function() _core;
  Future<void> _sourceWrite = Future.value();
  Future<void> _localSourceWrite = Future.value();

  Ref get _ref => _readRef();

  Future<BuiltProfile> build({
    required SetupState setupState,
    required ConfigInputs inputs,
  }) async {
    final recipe = await recipeOf(setupState: setupState, inputs: inputs);
    final ProfilePreview preview;
    try {
      preview = await _core().previewProfile(recipe);
    } on CoreMethodException catch (error) {
      if (error.kind != 'rejected') rethrow;
      return (recipe: recipe, digest: null, counts: noConfigCounts);
    }
    return (
      recipe: recipe,
      digest: preview.digest,
      counts: (
        groups: preview.proxyGroups.length,
        proxies: preview.proxies.length,
        rules: preview.rules,
      ),
    );
  }

  Future<Recipe> recipeOf({
    required SetupState setupState,
    required ConfigInputs inputs,
  }) async {
    final profileId = setupState.profileId;
    final type = setupState.profileType;
    var source = profileId != null && type != ProfileType.custom
        ? await sourceRecipeOf(
            profileId: profileId,
            type: type,
            trustInbounds: setupState.trustInbounds,
            scriptId:
                setupState.script?.id ??
                _ref.read(profileProvider(profileId))?.scriptId,
          )
        : Recipe(source: await _writeSource(setupState));
    source = await _injectLocalProxySource(
      source,
      setupState.profileId?.toString() ?? emptySourceName,
    );
    final localRules = await _localRulePatch(source);
    return source.withPatch([
      ...recipePatchOf(
        PatchInputs(
          patchConfig: inputs.patchConfig,
          overrides: setupState.overrides,
          bypassPrivateRoute: inputs.bypassPrivateRoute,
          appendSystemDns: inputs.appendSystemDns,
          addedRules: setupState.addedRules,
          defaultUA: globalState.packageInfo.ua,
          authentication: inputs.authentication.credentials,
          exitTargets: setupState.exitTargets,
          mitmModules: setupState.mitmModules,
          tailscale: await inputs.tailscale.withDefaultHostname(
            () => _ref.read(tailnetDefaultHostnameProvider.future),
          ),
        ),
      ),
      ...localRules,
    ], hostEffects: !_ref.read(isDeveloperBuildProvider));
  }

  Future<Recipe> _injectLocalProxySource(Recipe recipe, String name) async {
    await localProxyStore.init();
    final config = localProxyStore.config;
    if (!config.enabled || config.targetGroups.isEmpty) return recipe;
    final proxies = localProxyStore.proxies.where((proxy) => proxy.enabled);
    if (proxies.isEmpty) return recipe;
    final result =
        await compute<_LocalProxySourceInput, _LocalProxySourceResult>(
          _injectLocalProxySourceInIsolate,
          (
            source: await File(recipe.source).readAsBytes(),
            config: config,
            proxies: proxies.toList(),
          ),
        );
    final derived = Recipe(
      source: await appPath.getProfileSourcePath('${name}_local'),
      inbounds: recipe.inbounds,
      system: recipe.system,
      script: recipe.script,
      providers: recipe.providers,
      hostEffects: recipe.hostEffects,
      patch: recipe.patch,
    );
    final write = _localSourceWrite.then((_) async {
      await localProxyProviderGenerator.writeProviderYaml(
        result.providerYaml,
        providerPath: config.providerPath,
        validate: false,
      );
      await File(derived.source).writeAsStringAtomically(result.source);
    });
    _localSourceWrite = write.then((_) {}, onError: (_) {});
    await write;
    return derived;
  }

  Future<List<PatchEntry>> _localRulePatch(Recipe recipe) async {
    await localRuleStore.init();
    await localProxyStore.init();
    if (!localRuleStore.config.enabled) return const [];
    final rules = localRuleStore.rules.where((rule) => rule.enabled).toList();
    if (rules.isEmpty) return const [];
    final localNodeNames = localProxyStore.proxies
        .where((proxy) => proxy.enabled && proxy.name.isNotEmpty)
        .map((proxy) => proxy.name)
        .toList();
    final injected = await compute<_LocalRuleRecipeInput, List<Object?>>(
      _injectLocalRulesInIsolate,
      (
        source: await File(recipe.source).readAsBytes(),
        rules: rules,
        proxyMixinActive:
            localProxyStore.config.enabled &&
            localProxyStore.config.targetGroups.isNotEmpty &&
            localProxyStore.enabledCount > 0,
        localNodeNames: localNodeNames,
      ),
    );
    return [
      if (injected.isNotEmpty) PatchEntry.prepend(['rules'], injected),
    ];
  }

  /// A custom profile's proxies, groups and rules, or nothing without a
  /// profile, as the trusted source of its recipe.
  Future<String> _writeSource(SetupState setupState) async {
    final path = await appPath.getProfileSourcePath(
      setupState.profileId?.toString() ?? emptySourceName,
    );
    final injected = await _resolveInjectedProviders(setupState);
    final text = await encodeYamlTask({
      'proxies': appProxiesPayload(
        setupState.appProxies,
        dialers: setupState.proxyDialers,
        groups: setupState.proxyGroups,
      ),
      if (setupState.proxyGroups.isNotEmpty)
        'proxy-groups': [
          for (final group in setupState.proxyGroups) group.definition,
        ],
      'rules': [for (final rule in setupState.rules) rule.rawValue],
      if (injected.proxies.isNotEmpty) 'proxy-providers': injected.proxies,
      if (injected.rules.isNotEmpty) 'rule-providers': injected.rules,
    });
    final write = _sourceWrite.then((_) async {
      final file = File(path);
      if (await file.exists() && await file.readAsString() == text) {
        return;
      }
      await file.writeAsStringAtomically(text);
    });
    _sourceWrite = write.then((_) {}, onError: (_) {});
    await write;
    return path;
  }

  /// Only what the custom profile actually references is injected, so an
  /// app-level provider costs nothing in the profiles that never name it.
  Future<({Map<String, dynamic> proxies, Map<String, dynamic> rules})>
  _resolveInjectedProviders(SetupState setupState) async {
    final usedProxyProviders = <String>{
      for (final proxyGroup in setupState.proxyGroups) ...?proxyGroup.use,
    };
    final usedRuleProviders = <String>{
      for (final rule in setupState.rules) ...rule.ruleSets,
      if (setupState.profileType == ProfileType.custom)
        ...setupState.overrides.ruleSets,
    };
    if (usedProxyProviders.isEmpty && usedRuleProviders.isEmpty) {
      return (
        proxies: const <String, dynamic>{},
        rules: const <String, dynamic>{},
      );
    }
    final options = setupState.overrides.proxyProviders;
    final proxies = <String, dynamic>{};
    for (final entry in setupState.profileProviders.entries) {
      if (!usedProxyProviders.contains(entry.key)) {
        continue;
      }
      proxies[entry.key] = {
        'type': 'file',
        'path': await appPath.getProfilePath(entry.value.toString()),
        ...?options[entry.key]?.definition,
      };
    }
    final clashProvidersAction = _ref.read(
      clashProvidersActionProvider.notifier,
    );
    final ruleProviders = <String, dynamic>{};
    for (final provider in setupState.clashProviders) {
      if (!usedRuleProviders.contains(provider.label)) {
        continue;
      }
      final prepared = await clashProvidersAction.prepare(provider);
      ruleProviders[prepared.label] = prepared.definition(await prepared.path);
    }
    return (proxies: proxies, rules: ruleProviders);
  }
}

_LocalProxySourceResult _injectLocalProxySourceInIsolate(
  _LocalProxySourceInput input,
) {
  final document = loadPlainYaml(utf8.decode(input.source));
  if (document is! Map<String, dynamic>) {
    throw const FormatException('Profile source must contain a YAML map.');
  }
  final result = const LocalProxyConfigInjector().build(
    rawConfig: document,
    config: input.config,
    proxies: input.proxies,
  );
  final providerYaml = result.providerYaml!;
  localProxyProviderGenerator.validateGeneratedYaml(providerYaml);
  return (source: yaml.encode(result.config), providerYaml: providerYaml);
}

List<Object?> _injectLocalRulesInIsolate(_LocalRuleRecipeInput input) {
  final document = loadPlainYaml(utf8.decode(input.source));
  if (document is! Map<String, dynamic>) {
    throw const FormatException('Profile source must contain a YAML map.');
  }
  final config = <String, dynamic>{'rules': <Object?>[]};
  const LocalRuleConfigInjector().build(
    rawConfig: config,
    rules: input.rules,
    localProxyMixinActive: input.proxyMixinActive,
    localNodeNames: input.localNodeNames,
  );
  return List<Object?>.from(config['rules'] as List);
}
