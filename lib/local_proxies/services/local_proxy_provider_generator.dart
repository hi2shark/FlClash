import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart' as yaml_parser;

class LocalProxyProviderGenerator {
  const LocalProxyProviderGenerator();

  String generateYaml(List<LocalProxy> proxies) {
    final enabled = proxies.where((p) => p.enabled).toList();
    final proxyMaps = enabled.map(_buildProxyMap).toList();
    return yaml.encode({'proxies': proxyMaps});
  }

  Map<String, dynamic> _buildProxyMap(LocalProxy proxy) {
    final map = Map<String, dynamic>.from(proxy.config);
    final type = proxy.type;
    if (type == 'easytier') {
      _normalizeEasyTier(map);
    } else {
      map['port'] = _toPort(map['port']);
    }

    if (type == 'ssh') {
      _normalizeSshFields(map);
    }

    // Clean empty/null values regardless of protocol.
    map.removeWhere(
      (key, value) =>
          value == null ||
          value == '' ||
          (value is List && value.isEmpty) ||
          (value is Map && value.isEmpty),
    );

    if (type == 'nowhere') {
      _normalizeNowhere(proxy, map);
    } else {
      _normalizeAlpn(map);
    }

    if (type == 'anytls') {
      _normalizeEchOpts(map);
      _removeZeroValues(map, [
        'idle-session-check-interval',
        'idle-session-timeout',
        'min-idle-session',
      ]);
    }

    return map;
  }

  void _normalizeNowhere(LocalProxy proxy, Map<String, dynamic> map) {
    final server = map['server'];
    if (server is! String || server.isEmpty) {
      _invalidNowhere(proxy, 'server must be a non-empty string');
    }
    final port = map['port'];
    if (port is! int || port < 1 || port > 65535) {
      _invalidNowhere(proxy, 'port must be an integer from 1 to 65535');
    }
    final password = map['password'];
    if (password is! String || !_nowhereServiceKeyPattern.hasMatch(password)) {
      _invalidNowhere(
        proxy,
        'password must be exactly 32 lowercase hex characters',
      );
    }
    for (final key in _nowhereForbiddenKeys) {
      if (map.keys.any((candidate) => candidate.toLowerCase() == key)) {
        _invalidNowhere(proxy, 'NW2 option "$key" is not supported');
      }
    }
    void enumField(String key, Set<String> values, String fallback) {
      final value = map[key] ?? fallback;
      if (value is! String || !values.contains(value)) {
        _invalidNowhere(proxy, '$key must be one of ${values.join(', ')}');
      }
      map[key] = value;
    }

    enumField('net', {'tcp', 'udp'}, 'tcp');
    enumField('cipher', {'aes', 'chacha'}, 'aes');
    enumField('grade', {'core', 'full'}, 'core');
    enumField('udp-mode', {'socket', 'target'}, 'socket');
    enumField('congestion-controller', const {'', 'bbr', 'cubic', 'reno'}, '');
    final morph = map['morph'] ?? true;
    if (morph is! bool) {
      _invalidNowhere(proxy, 'morph must be a boolean');
    }
    map['morph'] = morph;
    final alpn = map['alpn'];
    if (alpn != null &&
        !(alpn is List && alpn.length == 1 && alpn.first == 'nw3')) {
      _invalidNowhere(proxy, 'ALPN must be omitted or [nw3]');
    }
    final pin = map['pin'] ?? '';
    if (pin is! String ||
        (pin != 'none' &&
            pin.isNotEmpty &&
            !_nowhereCertificatePinPattern.hasMatch(pin))) {
      _invalidNowhere(
        proxy,
        'pin must be empty, none or exactly 64 lowercase hex characters',
      );
    }
    map['pin'] = pin == 'none' ? '' : pin;
    final sni = map['sni'] ?? '';
    if (sni is! String) {
      _invalidNowhere(proxy, 'sni must be a string');
    }
    map['sni'] = sni == 'none' ? '' : sni;
    final skipCertVerify = map['skip-cert-verify'] ?? false;
    if (skipCertVerify is! bool) {
      _invalidNowhere(proxy, 'skip-cert-verify must be a boolean');
    }
    map['skip-cert-verify'] = skipCertVerify;
    final cwnd = _normalizeNonNegativeInteger(proxy, map, 'cwnd') ?? 0;
    if (cwnd > 0xffffffff) {
      _invalidNowhere(proxy, 'cwnd must be a non-negative 32-bit integer');
    }
    map['cwnd'] = cwnd;
    if (map['tfo'] != null && map['tfo'] is! bool) {
      _invalidNowhere(proxy, 'tfo must be a boolean');
    }
  }

  static final _nowhereServiceKeyPattern = RegExp(r'^[0-9a-f]{32}$');
  static final _nowhereCertificatePinPattern = RegExp(r'^[0-9a-f]{64}$');
  static const _nowhereForbiddenKeys = {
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
    'key',
    'spec',
  };

  int? _normalizeNonNegativeInteger(
    LocalProxy proxy,
    Map<String, dynamic> map,
    String field,
  ) {
    final value = map[field];
    if (value == null) return null;

    final parsed = value is int
        ? value
        : value is String
        ? int.tryParse(value)
        : null;
    if (parsed == null || parsed < 0) {
      _invalidNowhere(proxy, '$field must be a non-negative integer');
    }
    map[field] = parsed;
    return parsed;
  }

  Never _invalidNowhere(LocalProxy proxy, String message) {
    throw ArgumentError('Invalid Nowhere proxy "${proxy.name}": $message.');
  }

  int _toPort(dynamic value) {
    if (value is int) return value;
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) return parsed;
    }
    return 0;
  }

  void _normalizeEasyTier(Map<String, dynamic> map) {
    map.remove('server');
    map.remove('port');
    const listKeys = [
      'peers',
      'listeners',
      'mapped-listeners',
      'exit-nodes',
      'proxy-networks',
    ];
    for (final key in listKeys) {
      final value = map[key];
      if (value is String) {
        final items = const LineSplitter()
            .convert(value)
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList();
        if (items.isEmpty) {
          map.remove(key);
        } else {
          map[key] = items;
        }
      }
    }
  }

  void _normalizeSshFields(Map<String, dynamic> map) {
    _canonicalizeSshField(map, 'private-key', 'privateKey');
    _canonicalizeSshField(
      map,
      'private-key-passphrase',
      'privateKeyPassphrase',
    );
    _canonicalizeSshField(map, 'host-key', 'hostKey');
    _canonicalizeSshField(map, 'host-key-algorithms', 'hostKeyAlgorithms');
    map.remove('udp');
  }

  void _canonicalizeSshField(
    Map<String, dynamic> map,
    String canonicalKey,
    String legacyKey,
  ) {
    if (!map.containsKey(canonicalKey) && map.containsKey(legacyKey)) {
      map[canonicalKey] = map[legacyKey];
    }
    map.remove(legacyKey);
  }

  void _normalizeAlpn(Map<String, dynamic> map) {
    final alpn = map['alpn'];
    if (alpn is String && alpn.isNotEmpty) {
      map['alpn'] = alpn
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    } else if (alpn is! List) {
      map.remove('alpn');
    }
  }

  void _normalizeEchOpts(Map<String, dynamic> map) {
    final ech = map['ech-opts'];
    if (ech is! Map || ech['enable'] != true) {
      map.remove('ech-opts');
      return;
    }

    final normalized = <String, dynamic>{'enable': true};
    final config = ech['config']?.toString() ?? '';
    if (config.isNotEmpty) {
      normalized['config'] = config;
    }
    final queryServerName = ech['query-server-name']?.toString() ?? '';
    if (queryServerName.isNotEmpty) {
      normalized['query-server-name'] = queryServerName;
    }
    map['ech-opts'] = normalized;
  }

  void _removeZeroValues(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value == null || value == 0 || value == '') {
        map.remove(key);
      }
    }
  }

  String _resolveProviderPath(String homePath, String providerPath) {
    if (providerPath.isEmpty) {
      throw ArgumentError.value(
        providerPath,
        'providerPath',
        'Provider path must identify a file inside the application home.',
      );
    }

    final resolved = path.canonicalize(
      path.isAbsolute(providerPath)
          ? providerPath
          : path.join(homePath, providerPath),
    );
    if (!path.isWithin(homePath, resolved)) {
      throw ArgumentError.value(
        providerPath,
        'providerPath',
        'Provider path must resolve inside the application home directory.',
      );
    }
    return resolved;
  }

  Future<void> _validateTargetPath(
    String homePath,
    String targetPath,
    String providerPath, {
    required bool createParent,
  }) async {
    final homeDirectory = Directory(homePath);
    if (!await homeDirectory.exists()) {
      if (!createParent) {
        throw StateError('Application home directory no longer exists.');
      }
      await homeDirectory.create(recursive: true);
    }

    final parentPath = path.dirname(targetPath);
    final relativeParent = path.relative(parentPath, from: homePath);
    var currentPath = homePath;
    for (final component in path.split(relativeParent)) {
      if (component.isEmpty || component == '.') continue;
      currentPath = path.join(currentPath, component);
      final entityType = await FileSystemEntity.type(
        currentPath,
        followLinks: false,
      );
      if (entityType == FileSystemEntityType.notFound) {
        if (!createParent) {
          throw StateError('Provider parent directory no longer exists.');
        }
        await Directory(currentPath).create();
      } else if (entityType != FileSystemEntityType.directory) {
        throw ArgumentError.value(
          providerPath,
          'providerPath',
          'Provider path must not traverse symbolic links or non-directories.',
        );
      }
    }

    final realHome = path.canonicalize(
      await homeDirectory.resolveSymbolicLinks(),
    );
    final realParent = path.canonicalize(
      await Directory(parentPath).resolveSymbolicLinks(),
    );
    if (!path.equals(realHome, realParent) &&
        !path.isWithin(realHome, realParent)) {
      throw ArgumentError.value(
        providerPath,
        'providerPath',
        'Provider path must remain inside the application home directory.',
      );
    }

    final targetType = await FileSystemEntity.type(
      targetPath,
      followLinks: false,
    );
    if (targetType != FileSystemEntityType.notFound &&
        targetType != FileSystemEntityType.file) {
      throw ArgumentError.value(
        providerPath,
        'providerPath',
        'Provider target must be a regular file, not a link or directory.',
      );
    }
  }

  void validateGeneratedYaml(String content) {
    late final dynamic document;
    try {
      document = yaml_parser.loadYaml(content);
    } catch (error) {
      throw FormatException('Generated provider YAML is invalid: $error');
    }
    if (document is! Map || document['proxies'] is! List) {
      throw const FormatException(
        'Generated provider YAML must contain a proxies list.',
      );
    }
  }

  Future<File?> _backupProviderTarget(
    File targetFile,
    Directory temporaryDirectory,
  ) async {
    final targetType = await FileSystemEntity.type(
      targetFile.path,
      followLinks: false,
    );
    if (targetType == FileSystemEntityType.notFound) return null;
    if (targetType != FileSystemEntityType.file) {
      throw StateError('Provider target changed before replacement.');
    }

    final backupFile = File(
      path.join(
        temporaryDirectory.path,
        '.${path.basename(targetFile.path)}.backup',
      ),
    );
    await targetFile.copy(backupFile.path);
    return backupFile;
  }

  Future<void> _replaceProviderTarget({
    required File temporaryFile,
    required File targetFile,
    required File? backupFile,
  }) async {
    try {
      await temporaryFile.rename(targetFile.path);
    } catch (error, stackTrace) {
      await _restoreProviderTarget(targetFile, backupFile);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> _restoreProviderTarget(File targetFile, File? backupFile) async {
    try {
      await _removeTargetEntry(targetFile.path);
      if (backupFile == null) return;
      if (!await backupFile.exists()) {
        throw StateError('Provider backup is missing.');
      }
      try {
        await backupFile.rename(targetFile.path);
      } catch (_) {
        await backupFile.copy(targetFile.path);
      }
    } catch (error) {
      commonPrint.log(
        'Failed to restore local proxy provider after replacement failure: $error',
        logLevel: LogLevel.warning,
      );
    }
  }

  Future<void> _removeTargetEntry(String targetPath) async {
    final targetType = await FileSystemEntity.type(
      targetPath,
      followLinks: false,
    );
    if (targetType == FileSystemEntityType.notFound) return;
    if (targetType == FileSystemEntityType.file) {
      await File(targetPath).delete();
      return;
    }
    if (targetType == FileSystemEntityType.link) {
      await Link(targetPath).delete();
      return;
    }
    if (targetType == FileSystemEntityType.directory) {
      await Directory(targetPath).delete();
      return;
    }
    throw FileSystemException(
      'Unsupported provider target type during restore',
      targetPath,
    );
  }

  Future<String> get _targetPath async => path.join(
    await appPath.homeDirPath,
    'proxy_providers',
    'flclash-local.yaml',
  );

  Future<String> writeProviderFile(
    List<LocalProxy> proxies, {
    required String providerPath,
  }) async {
    final enabled = proxies.where((p) => p.enabled).toList();
    if (enabled.isEmpty) {
      return '';
    }

    return writeProviderYaml(generateYaml(enabled), providerPath: providerPath);
  }

  Future<String> writeProviderYaml(
    String yamlString, {
    required String providerPath,
    bool validate = true,
  }) async {
    if (validate) {
      validateGeneratedYaml(yamlString);
    }
    final homePath = path.canonicalize(await appPath.homeDirPath);
    final targetPath = _resolveProviderPath(homePath, providerPath);
    await _validateTargetPath(
      homePath,
      targetPath,
      providerPath,
      createParent: true,
    );

    Directory? temporaryDirectory;
    try {
      final targetFile = File(targetPath);
      final targetDirectory = targetFile.parent;
      temporaryDirectory = await targetDirectory.createTemp(
        '.flclash-provider-',
      );
      final temporaryFile = File(
        path.join(temporaryDirectory.path, '.${path.basename(targetPath)}.tmp'),
      );
      await temporaryFile.writeAsString(
        yamlString,
        encoding: utf8,
        flush: true,
      );
      if (validate) {
        validateGeneratedYaml(await temporaryFile.readAsString(encoding: utf8));
      }
      await _validateTargetPath(
        homePath,
        targetPath,
        providerPath,
        createParent: false,
      );
      final backupFile = await _backupProviderTarget(
        targetFile,
        temporaryDirectory,
      );
      await _replaceProviderTarget(
        temporaryFile: temporaryFile,
        targetFile: targetFile,
        backupFile: backupFile,
      );
      return targetPath;
    } finally {
      final directory = temporaryDirectory;
      if (directory != null && await directory.exists()) {
        await directory.delete(recursive: true);
      }
    }
  }

  Future<void> deleteProviderFile() async {
    final file = File(await _targetPath);
    await file.safeDelete();
  }
}

const localProxyProviderGenerator = LocalProxyProviderGenerator();
