import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:fl_clash/models/local_proxy.dart';

class LocalProxyParseResult {
  final LocalProxy? proxy;
  final String raw;
  final String? error;
  final List<String> warnings;

  const LocalProxyParseResult({
    this.proxy,
    required this.raw,
    this.error,
    this.warnings = const [],
  });
}

class LocalProxyParser {
  const LocalProxyParser();

  List<LocalProxyParseResult> parseMany(String text) {
    final lines = const LineSplitter()
        .convert(text)
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    return lines.map(_parseUri).toList();
  }

  LocalProxyParseResult _parseUri(String raw) {
    try {
      final uri = Uri.parse(raw);
      final scheme = uri.scheme.toLowerCase();
      return switch (scheme) {
        'ss' => _parseSs(uri, raw),
        'vless' => _parseVless(uri, raw),
        'trojan' => _parseTrojan(uri, raw),
        'anytls' => _parseAnyTLS(uri, raw),
        'nowhere' => _parseNowhere(uri, raw),
        'vmess' => _parseVmess(uri, raw),
        'ssr' => _parseSsr(raw),
        'hysteria' => _parseHysteria(uri, raw),
        'hysteria2' || 'hy2' => _parseHysteria2(uri, raw, scheme),
        'tuic' => _parseTUIC(uri, raw),
        'socks' ||
        'socks5' ||
        'socks5h' ||
        'http' ||
        'https' => _parseSocksOrHttp(uri, raw, scheme),
        'mierus' => _parseMierus(uri, raw),
        _ => LocalProxyParseResult(
          raw: raw,
          error: 'Unsupported protocol: ${uri.scheme}',
        ),
      };
    } catch (e) {
      return LocalProxyParseResult(raw: raw, error: e.toString());
    }
  }

  String _decodeBase64(String input) {
    final normalized = input.padRight(
      input.length + (4 - input.length % 4) % 4,
      '=',
    );
    try {
      return utf8.decode(base64Url.decode(normalized));
    } on FormatException {
      return utf8.decode(base64.decode(normalized));
    }
  }

  String? _tryDecodeBase64(String input) {
    try {
      return _decodeBase64(input);
    } catch (_) {
      return null;
    }
  }

  String _decodeUrlSafeBase64(String input) {
    final normalized = input
        .replaceAll('-', '+')
        .replaceAll('_', '/')
        .padRight(input.length + (4 - input.length % 4) % 4, '=');
    try {
      return utf8.decode(base64Url.decode(normalized));
    } on FormatException {
      return utf8.decode(base64.decode(normalized));
    }
  }

  String? _decodeFragment(String fragment) {
    if (fragment.isEmpty) return null;
    try {
      return Uri.decodeComponent(fragment);
    } catch (_) {
      return fragment;
    }
  }

  String _buildName(String? fragment, String type, String server) {
    if (fragment != null && fragment.isNotEmpty) return fragment;
    return 'Local | ${type.toUpperCase()} | $server';
  }

  int _parsePort(String value) {
    final port = int.tryParse(value);
    if (port == null || port < 1 || port > 65535) {
      throw Exception('Invalid port: $value');
    }
    return port;
  }

  int _parsePortOrDefault(String? value, int defaultPort) {
    if (value == null || value.isEmpty) return defaultPort;
    return _parsePort(value);
  }

  bool _parseBoolQuery(String? value) {
    return value == '1' || value?.toLowerCase() == 'true';
  }

  List<String> _parseAlpn(String? value) {
    if (value == null || value.isEmpty) return [];
    return value
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  Map<String, dynamic>? _parseEch(String? value) {
    if (value == null || value.isEmpty) return null;
    return {'enable': true, 'config': value};
  }

  LocalProxyParseResult _parseSs(Uri uri, String raw) {
    late final String server;
    late final int port;
    late final String method;
    late final String password;
    final fragment = _decodeFragment(uri.fragment);

    if (uri.host.isNotEmpty && uri.userInfo.isNotEmpty) {
      server = uri.host;
      port = _parsePort(uri.port.toString());
      final decoded = _decodeBase64(uri.userInfo);
      final splitIndex = decoded.indexOf(':');
      if (splitIndex == -1) {
        return LocalProxyParseResult(raw: raw, error: 'Invalid SS user info');
      }
      method = decoded.substring(0, splitIndex);
      password = decoded.substring(splitIndex + 1);
    } else {
      final body = raw.substring('ss://'.length);
      final hashIndex = body.indexOf('#');
      final b64Part = hashIndex == -1 ? body : body.substring(0, hashIndex);
      final decoded = _decodeBase64(b64Part);
      final atIndex = decoded.lastIndexOf('@');
      if (atIndex == -1) {
        return LocalProxyParseResult(raw: raw, error: 'Invalid SS URI');
      }
      final userInfo = decoded.substring(0, atIndex);
      final hostPort = decoded.substring(atIndex + 1);
      final colonIndex = hostPort.lastIndexOf(':');
      if (colonIndex == -1) {
        return LocalProxyParseResult(raw: raw, error: 'Invalid SS host:port');
      }
      server = hostPort.substring(0, colonIndex);
      port = _parsePort(hostPort.substring(colonIndex + 1));
      final splitIndex = userInfo.indexOf(':');
      if (splitIndex == -1) {
        return LocalProxyParseResult(raw: raw, error: 'Invalid SS user info');
      }
      method = userInfo.substring(0, splitIndex);
      password = userInfo.substring(splitIndex + 1);
    }

    if (method.isEmpty || password.isEmpty) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'SS method or password is empty',
      );
    }

    final warnings = <String>[];
    if (uri.queryParameters.isNotEmpty) {
      warnings.add('Plugin/extended SS options are not fully supported');
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: _buildName(fragment, 'ss', server),
        type: 'ss',
        config: {
          'name': _buildName(fragment, 'ss', server),
          'type': 'ss',
          'server': server,
          'port': port,
          'cipher': method,
          'password': password,
          'udp': true,
        },
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      warnings: warnings,
    );
  }

  LocalProxyParseResult _parseVless(Uri uri, String raw) {
    if (uri.userInfo.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'VLESS UUID is empty');
    }
    final uuid = uri.userInfo;
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'VLESS server is empty');
    }
    final port = _parsePort(uri.port.toString());
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);

    var network = (query['type'] ?? 'tcp').toLowerCase();
    final headerType = (query['headerType'] ?? '').toLowerCase();
    if (network == 'tcp' && headerType == 'http') {
      network = 'http';
    } else if (network == 'http') {
      network = 'h2';
    }
    final security = query['security'];
    final tls = security == 'tls' || security == 'reality';
    final servername = query['sni'] ?? query['host'] ?? server;

    final config = <String, dynamic>{
      'name': _buildName(fragment, 'vless', server),
      'type': 'vless',
      'server': server,
      'port': port,
      'uuid': uuid,
      'network': network,
      'tls': tls,
      'servername': servername,
      'udp': true,
    };

    if (query['flow'] != null && query['flow']!.isNotEmpty) {
      config['flow'] = query['flow'];
    }
    if (query['encryption'] != null && query['encryption']!.isNotEmpty) {
      config['encryption'] = query['encryption'];
    }
    if (query['fp'] != null && query['fp']!.isNotEmpty) {
      config['client-fingerprint'] = query['fp'];
    }
    if (query['alpn'] != null && query['alpn']!.isNotEmpty) {
      config['alpn'] = query['alpn']!
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (query['insecure'] == '1' ||
        query['allowInsecure'] == '1' ||
        query['allow_insecure'] == '1') {
      config['skip-cert-verify'] = true;
    }
    final packetEncoding = query['packetEncoding'] ?? query['packetencoding'];
    if (packetEncoding != null && packetEncoding.isNotEmpty) {
      config['packet-encoding'] = packetEncoding;
      if (packetEncoding == 'xudp') {
        config['xudp'] = true;
      } else if (packetEncoding == 'packet') {
        config['packet-addr'] = true;
      }
    }
    if (security == 'reality') {
      final realityOpts = <String, dynamic>{};
      if (query['pbk'] != null) realityOpts['public-key'] = query['pbk'];
      if (query['sid'] != null) realityOpts['short-id'] = query['sid'];
      if (realityOpts.isNotEmpty) {
        config['reality-opts'] = realityOpts;
      }
    }

    _applyVmessNetworkOpts(
      config,
      network,
      query['host'] ?? '',
      query['path'] ?? '',
      serviceName: query['serviceName'] ?? '',
      mode: query['mode'] ?? '',
      extra: query['extra'] ?? '',
    );

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: _buildName(fragment, 'vless', server),
        type: 'vless',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseTrojan(Uri uri, String raw) {
    if (uri.userInfo.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Trojan password is empty');
    }
    final password = uri.userInfo;
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Trojan server is empty');
    }
    final port = _parsePort(uri.port.toString());
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);

    var network = (query['type'] ?? 'tcp').toLowerCase();
    final headerType = (query['headerType'] ?? '').toLowerCase();
    if (network == 'tcp' && headerType == 'http') {
      network = 'http';
    } else if (network == 'http') {
      network = 'h2';
    }
    final security = query['security'];
    final sni = query['sni'] ?? query['host'] ?? server;
    final skipCertVerify =
        query['allowInsecure'] == '1' ||
        query['allow_insecure'] == '1' ||
        query['insecure'] == '1';
    final tls =
        security == null ||
        security == 'tls' ||
        security == 'reality' ||
        security.isEmpty;

    final config = <String, dynamic>{
      'name': _buildName(fragment, 'trojan', server),
      'type': 'trojan',
      'server': server,
      'port': port,
      'password': password,
      'sni': sni,
      'network': network,
      'tls': tls,
      'udp': true,
      'skip-cert-verify': skipCertVerify,
    };

    if (query['fp'] != null && query['fp']!.isNotEmpty) {
      config['client-fingerprint'] = query['fp'];
    }
    if (query['alpn'] != null && query['alpn']!.isNotEmpty) {
      config['alpn'] = query['alpn']!
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (security == 'reality') {
      final realityOpts = <String, dynamic>{};
      if (query['pbk'] != null) realityOpts['public-key'] = query['pbk'];
      if (query['sid'] != null) realityOpts['short-id'] = query['sid'];
      if (realityOpts.isNotEmpty) {
        config['reality-opts'] = realityOpts;
      }
    }

    _applyVmessNetworkOpts(
      config,
      network,
      query['host'] ?? '',
      query['path'] ?? '',
      serviceName: query['serviceName'] ?? '',
      mode: query['mode'] ?? '',
      extra: query['extra'] ?? '',
    );

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: _buildName(fragment, 'trojan', server),
        type: 'trojan',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseAnyTLS(Uri uri, String raw) {
    final userInfo = uri.userInfo;
    if (userInfo.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'AnyTLS password is empty');
    }
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'AnyTLS server is empty');
    }
    final port = _parsePortOrDefault(
      uri.port == 0 ? null : uri.port.toString(),
      443,
    );
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);

    final colonIndex = userInfo.indexOf(':');
    final password = colonIndex != -1
        ? userInfo.substring(colonIndex + 1)
        : userInfo;

    final config = <String, dynamic>{
      'name': _buildName(fragment, 'anytls', server),
      'type': 'anytls',
      'server': server,
      'port': port,
      'password': password,
      'udp': true,
    };

    if (query['sni'] != null && query['sni']!.isNotEmpty) {
      config['sni'] = query['sni'];
    }
    final alpn = _parseAlpn(query['alpn']);
    if (alpn.isNotEmpty) {
      config['alpn'] = alpn;
    }
    final fingerprint = query['hpkp'] ?? query['fp'];
    if (fingerprint != null && fingerprint.isNotEmpty) {
      config['fingerprint'] = fingerprint;
    }
    if (query['client-fingerprint'] != null &&
        query['client-fingerprint']!.isNotEmpty) {
      config['client-fingerprint'] = query['client-fingerprint'];
    }
    if (_parseBoolQuery(query['insecure'])) {
      config['skip-cert-verify'] = true;
    }
    final ech = _parseEch(query['ech']);
    if (ech != null) {
      config['ech-opts'] = ech;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: _buildName(fragment, 'anytls', server),
        type: 'anytls',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  String? _rawUserInfo(String raw) {
    final schemeEnd = raw.indexOf('://');
    if (schemeEnd == -1) return null;

    final authorityStart = schemeEnd + 3;
    var authorityEnd = raw.length;
    for (final separator in ['/', '?', '#']) {
      final index = raw.indexOf(separator, authorityStart);
      if (index != -1 && index < authorityEnd) {
        authorityEnd = index;
      }
    }
    final authority = raw.substring(authorityStart, authorityEnd);
    final atIndex = authority.lastIndexOf('@');
    if (atIndex == -1) return null;
    return authority.substring(0, atIndex);
  }

  Map<String, String> _parseFirstQueryParameters(String query) {
    final parameters = <String, String>{};
    if (query.isEmpty) return parameters;

    for (final component in query.split('&')) {
      if (component.isEmpty) continue;
      final separator = component.indexOf('=');
      final rawKey = separator == -1
          ? component
          : component.substring(0, separator);
      final key = Uri.decodeComponent(rawKey);
      if (parameters.containsKey(key)) continue;

      final rawValue = separator == -1
          ? ''
          : component.substring(separator + 1);
      parameters[key] = Uri.decodeComponent(rawValue);
    }
    return parameters;
  }

  List<String> _queryValuesPreservingPlus(String query, String key) {
    final values = <String>[];
    if (query.isEmpty) return values;

    for (final component in query.split('&')) {
      if (component.isEmpty) continue;
      final separator = component.indexOf('=');
      final rawKey = separator == -1
          ? component
          : component.substring(0, separator);
      if (Uri.decodeComponent(rawKey) != key) continue;
      final rawValue = separator == -1
          ? ''
          : component.substring(separator + 1);
      values.add(Uri.decodeComponent(rawValue));
    }
    return values;
  }

  static const _nowhereMaxPoolSize = 256;
  static const _nowhereAlpnNw2 = 'nw2';
  static const _nowhereAlpnNw3 = 'nw3';
  static final _nowhereServiceKeyPattern = RegExp(r'^[0-9a-f]{32}$');
  static final _nowhereCertificatePinPattern = RegExp(r'^[0-9a-f]{64}$');
  static const _nowhereNw2QueryKeys = {
    'up',
    'down',
    'mux',
    'pool',
    'ech',
    'fp',
  };
  static const _nowhereNw3QueryKeys = {'net', 'cipher', 'grade', 'udp'};
  static const _nowhereNw3AllowedKeys = {
    'net',
    'morph',
    'grade',
    'cipher',
    'udp',
    'sni',
    'pin',
    'insecure',
    'alpn',
  };

  bool _isNowhereCarrier(String value) => value == 'tcp' || value == 'udp';

  String _rawQueryString(String raw) {
    final hashIndex = raw.indexOf('#');
    final withoutFragment = hashIndex == -1 ? raw : raw.substring(0, hashIndex);
    final queryIndex = withoutFragment.indexOf('?');
    if (queryIndex == -1) return '';
    return withoutFragment.substring(queryIndex + 1);
  }

  bool _hasLiteralNowhereQuery(String rawQuery, Set<String> names) {
    if (rawQuery.isEmpty) return false;
    for (final pair in rawQuery.split('&')) {
      final sep = pair.indexOf('=');
      final rawKey = sep == -1 ? pair : pair.substring(0, sep);
      if (names.contains(rawKey)) {
        return true;
      }
    }
    return false;
  }

  /// Mirrors Nowhere 3.5's literal-key first-value query parser: keys match
  /// literally without percent-decoding, the first occurrence of a recognized
  /// key wins (ignoring later duplicates), and values are strictly UTF-8
  /// percent-decoded.
  Map<String, String> _parseNowhereNw3Query(
    String rawQuery,
    Set<String> allowed,
  ) {
    final values = <String, String>{};
    if (rawQuery.isEmpty) return values;
    for (final pair in rawQuery.split('&')) {
      final sep = pair.indexOf('=');
      final rawKey = sep == -1 ? pair : pair.substring(0, sep);
      if (!allowed.contains(rawKey) || values.containsKey(rawKey)) {
        continue;
      }
      final rawValue = sep == -1 ? '' : pair.substring(sep + 1);
      values[rawKey] = _decodeNowhereQueryComponent(rawValue);
    }
    return values;
  }

  String _decodeNowhereQueryComponent(String raw) {
    final bytes = <int>[];
    for (var i = 0; i < raw.length;) {
      final unit = raw.codeUnitAt(i);
      if (unit == 0x25 /* % */ ) {
        if (i + 2 >= raw.length) {
          throw const FormatException('Invalid percent encoding');
        }
        final hi = _hexDigit(raw.codeUnitAt(i + 1));
        final lo = _hexDigit(raw.codeUnitAt(i + 2));
        if (hi == null || lo == null) {
          throw const FormatException('Invalid percent encoding');
        }
        bytes.add((hi << 4) | lo);
        i += 3;
      } else if (unit > 0x7F) {
        bytes.addAll(utf8.encode(raw[i]));
        i++;
      } else {
        bytes.add(unit);
        i++;
      }
    }
    return utf8.decode(bytes);
  }

  int? _hexDigit(int codeUnit) {
    if (codeUnit >= 0x30 && codeUnit <= 0x39) return codeUnit - 0x30;
    if (codeUnit >= 0x61 && codeUnit <= 0x66) return codeUnit - 0x61 + 10;
    if (codeUnit >= 0x41 && codeUnit <= 0x46) return codeUnit - 0x41 + 10;
    return null;
  }

  bool _parseGoBool(String raw) => switch (raw) {
    '1' || 't' || 'T' || 'TRUE' || 'true' || 'True' => true,
    _ => false,
  };

  String? _validateNowhereUtf8Value(
    String field,
    String value, {
    bool required = false,
  }) {
    if (required && value.isEmpty) {
      return 'Nowhere $field is empty';
    }
    try {
      if (utf8.encode(value).length > 255) {
        return 'Nowhere $field exceeds 255 UTF-8 bytes';
      }
    } catch (_) {
      return 'Nowhere $field must be valid UTF-8';
    }
    return null;
  }

  LocalProxyParseResult _parseNowhere(Uri uri, String raw) {
    final rawUserInfo = _rawUserInfo(raw);
    if (rawUserInfo == null || rawUserInfo.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Nowhere key is empty');
    }
    if (rawUserInfo.contains(':')) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere URI must not contain a password component',
      );
    }

    final password = Uri.decodeComponent(rawUserInfo);
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Nowhere server is empty');
    }
    final port = _parsePortOrDefault(
      uri.port == 0 ? null : uri.port.toString(),
      443,
    );
    final rawQuery = _rawQueryString(raw);
    final fragment = _decodeFragment(uri.fragment);
    final name = _buildName(fragment, 'nowhere', server);

    final hasNW2 = _hasLiteralNowhereQuery(rawQuery, _nowhereNw2QueryKeys);
    final hasNW3 = _hasLiteralNowhereQuery(rawQuery, _nowhereNw3QueryKeys);
    final alpnValues = _queryValuesPreservingPlus(rawQuery, 'alpn');
    var alpnNW2 = false;
    var alpnNW3 = false;
    if (alpnValues.isNotEmpty) {
      if (alpnValues.length != 1 ||
          (alpnValues.first != _nowhereAlpnNw2 &&
              alpnValues.first != _nowhereAlpnNw3)) {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere ALPN must be $_nowhereAlpnNw3 or $_nowhereAlpnNw2',
        );
      }
      alpnNW2 = alpnValues.first == _nowhereAlpnNw2;
      alpnNW3 = alpnValues.first == _nowhereAlpnNw3;
    }
    if ((hasNW2 || alpnNW2) && (hasNW3 || alpnNW3)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere 2 and Nowhere 3 options cannot be combined',
      );
    }

    final isNW3 =
        hasNW3 ||
        alpnNW3 ||
        (!hasNW2 && !alpnNW2 && _nowhereServiceKeyPattern.hasMatch(password));
    if (isNW3) {
      return _parseNowhere3(
        raw: raw,
        name: name,
        server: server,
        port: port,
        password: password,
        rawQuery: rawQuery,
        alpnNW3: alpnNW3,
      );
    }

    final passwordError = _validateNowhereUtf8Value(
      'key',
      password,
      required: true,
    );
    if (passwordError != null) {
      return LocalProxyParseResult(raw: raw, error: passwordError);
    }

    final query = _parseFirstQueryParameters(uri.query);
    final warnings = <String>[];

    final upValue = query['up'] ?? '';
    final downValue = query['down'] ?? '';
    if ((upValue.isEmpty) != (downValue.isEmpty)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere up and down must both be set or both omitted',
      );
    }

    late final String up;
    late final String down;
    if (upValue.isNotEmpty) {
      up = upValue;
      down = downValue;
    } else {
      up = 'udp';
      down = 'udp';
    }
    if (!_isNowhereCarrier(up) || !_isNowhereCarrier(down)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere carrier must be tcp or udp',
      );
    }

    var mux = 0;
    final muxValue = query['mux'];
    if (muxValue != null && muxValue.isNotEmpty) {
      final parsedMux = int.tryParse(muxValue);
      if (parsedMux == null || (parsedMux != 0 && parsedMux != 1)) {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere mux must be 0 or 1',
        );
      }
      mux = parsedMux;
      if (mux == 1 && up == 'udp' && down == 'udp') {
        warnings.add('Nowhere mux=1 is canonicalized to 0 for udp/udp');
        mux = 0;
      }
    }
    final dedicatedTcpTcp = up == 'tcp' && down == 'tcp' && mux == 0;

    final config = <String, dynamic>{
      'name': name,
      'type': 'nowhere',
      'server': server,
      'port': port,
      'password': password,
      'udp': true,
      'up': up,
      'down': down,
      'network': up,
    };

    final sni = query['sni'];
    if (sni != null && sni.isNotEmpty && sni != 'none') {
      config['sni'] = sni;
    }
    config['alpn'] = [_nowhereAlpnNw2];
    if (mux == 1) {
      config['mux'] = 1;
    }

    final poolValue = query['pool'];
    if (poolValue != null && poolValue.isNotEmpty) {
      var pool = int.tryParse(poolValue);
      if (pool == null) {
        warnings.add('Nowhere pool is not an integer; ignoring it');
      } else if (pool < 0) {
        warnings.add('Nowhere pool must be non-negative; ignoring it');
      } else if (dedicatedTcpTcp) {
        if (pool > _nowhereMaxPoolSize) {
          warnings.add(
            'Nowhere pool exceeds $_nowhereMaxPoolSize; using $_nowhereMaxPoolSize',
          );
          pool = _nowhereMaxPoolSize;
        }
        config['pool'] = pool;
      } else if (pool != 0) {
        warnings.add(
          'Nowhere pool is only effective for dedicated tcp/tcp; ignoring it',
        );
      }
    }
    if (_parseBoolQuery(query['insecure'])) {
      config['skip-cert-verify'] = true;
    }
    final fingerprint = query['fp'];
    if (fingerprint != null && fingerprint.isNotEmpty) {
      config['fingerprint'] = fingerprint;
    }
    final pin = query['pin'];
    if (pin != null && pin.isNotEmpty && pin != 'none') {
      config['pin'] = pin;
    }
    final morphValue = query['morph'];
    if (morphValue != null && morphValue.isNotEmpty) {
      if (morphValue != '0' && morphValue != '1') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere morph must be 0 or 1',
        );
      }
      if (morphValue == '1') {
        config['morph'] = true;
      }
    }
    final ech = _parseEch(query['ech']);
    if (ech != null) {
      config['ech-opts'] = ech;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'nowhere',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      warnings: warnings,
    );
  }

  LocalProxyParseResult _parseNowhere3({
    required String raw,
    required String name,
    required String server,
    required int port,
    required String password,
    required String rawQuery,
    required bool alpnNW3,
  }) {
    if (!_nowhereServiceKeyPattern.hasMatch(password)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere 3 shared key must be 32 lowercase hex characters',
      );
    }

    final Map<String, String> query;
    try {
      query = _parseNowhereNw3Query(rawQuery, _nowhereNw3AllowedKeys);
    } on FormatException {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere query has invalid percent encoding or UTF-8',
      );
    }

    var net = 'tcp';
    if (query.containsKey('net')) {
      final rawNet = query['net']!;
      if (rawNet != 'tcp' && rawNet != 'udp') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere net must be tcp or udp',
        );
      }
      net = rawNet;
    }

    String? grade;
    if (query.containsKey('grade')) {
      final rawGrade = query['grade']!;
      if (rawGrade != 'full' && rawGrade != 'core') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere grade must be full or core',
        );
      }
      grade = rawGrade;
    }

    String? cipher;
    if (query.containsKey('cipher')) {
      final rawCipher = query['cipher']!;
      if (rawCipher != 'chacha' && rawCipher != 'aes') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere cipher must be chacha or aes',
        );
      }
      cipher = rawCipher;
    }

    String? udpMode;
    if (query.containsKey('udp')) {
      final rawUDPMode = query['udp']!;
      if (rawUDPMode != 'socket' && rawUDPMode != 'target') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere udp must be socket or target',
        );
      }
      udpMode = rawUDPMode;
    }

    bool? morph;
    if (query.containsKey('morph')) {
      final rawMorph = query['morph']!;
      if (rawMorph == '0') {
        morph = false;
      } else if (rawMorph == '1') {
        morph = true;
      } else {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere morph must be 0 or 1',
        );
      }
    }

    String? pin;
    final rawPin = query['pin'];
    if (rawPin != null && rawPin.isNotEmpty && rawPin != 'none') {
      if (!_nowhereCertificatePinPattern.hasMatch(rawPin)) {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere pin must be 64 lowercase hex characters',
        );
      }
      pin = rawPin;
    }

    final config = <String, dynamic>{
      'name': name,
      'type': 'nowhere',
      'server': server,
      'port': port,
      'password': password,
      'udp': true,
      'net': net,
    };
    if (alpnNW3) {
      config['alpn'] = [_nowhereAlpnNw3];
    }
    if (morph != null) {
      config['morph'] = morph;
    }
    if (grade != null) {
      config['grade'] = grade;
    }
    if (cipher != null) {
      config['cipher'] = cipher;
    }
    if (udpMode != null) {
      config['udp-mode'] = udpMode;
    }
    final sni = query['sni'];
    if (sni != null && sni.isNotEmpty && sni != 'none') {
      config['sni'] = sni;
    }
    if (pin != null) {
      config['pin'] = pin;
    }
    final rawInsecure = query['insecure'];
    if (rawInsecure != null && _parseGoBool(rawInsecure)) {
      config['skip-cert-verify'] = true;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'nowhere',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseVmess(Uri uri, String raw) {
    final body = raw.substring('vmess://'.length);
    final decoded = _tryDecodeBase64(body);
    if (decoded != null) {
      try {
        final json = jsonDecode(decoded) as Map<String, dynamic>;
        return _parseVmessJson(json, raw);
      } catch (_) {}
    }
    return _parseVmessXray(uri, raw);
  }

  LocalProxyParseResult _parseVmessJson(Map<String, dynamic> json, String raw) {
    final server = json['add']?.toString() ?? '';
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'VMess server is empty');
    }
    final uuid = json['id']?.toString() ?? '';
    if (uuid.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'VMess UUID is empty');
    }
    final name = _buildName(json['ps']?.toString(), 'vmess', server);
    final portRaw = json['port'];
    final port = portRaw is int
        ? portRaw
        : int.tryParse(portRaw?.toString() ?? '') ?? 0;
    if (port < 1 || port > 65535) {
      return LocalProxyParseResult(raw: raw, error: 'VMess port is invalid');
    }

    var network = (json['net']?.toString() ?? 'tcp').toLowerCase();
    if (json['type']?.toString() == 'http') {
      network = 'http';
    } else if (network == 'http') {
      network = 'h2';
    }

    final cipher = (json['scy']?.toString() ?? '').isNotEmpty
        ? json['scy'].toString()
        : 'auto';
    final alterId = json['aid'] is int
        ? json['aid'] as int
        : int.tryParse(json['aid']?.toString() ?? '') ?? 0;

    final config = <String, dynamic>{
      'name': name,
      'type': 'vmess',
      'server': server,
      'port': port,
      'uuid': uuid,
      'alterId': alterId,
      'cipher': cipher,
      'udp': true,
      'xudp': true,
      'tls': false,
      'skip-cert-verify': false,
      'network': network,
    };

    final sni = json['sni']?.toString() ?? '';
    final tlsRaw = json['tls']?.toString().toLowerCase() ?? '';
    if (tlsRaw.endsWith('tls')) {
      config['tls'] = true;
      final alpn = _parseAlpn(json['alpn']?.toString());
      if (alpn.isNotEmpty) {
        config['alpn'] = alpn;
      }
    }
    if (sni.isNotEmpty) {
      config['servername'] = sni;
    }

    final host = json['host']?.toString() ?? '';
    final path = json['path']?.toString() ?? '';
    _applyVmessNetworkOpts(config, network, host, path);

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'vmess',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseVmessXray(Uri uri, String raw) {
    final server = uri.host;
    if (server.isEmpty || uri.port == 0) {
      return LocalProxyParseResult(raw: raw, error: 'Invalid VMess URI');
    }
    final uuid = uri.userInfo;
    if (uuid.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'VMess UUID is empty');
    }
    final query = uri.queryParameters;
    final name = _buildName(_decodeFragment(uri.fragment), 'vmess', server);

    var network = (query['type'] ?? 'tcp').toLowerCase();
    final fakeType = (query['headerType'] ?? '').toLowerCase();
    if (network == 'tcp' && fakeType == 'http') {
      network = 'http';
    } else if (network == 'http') {
      network = 'h2';
    }

    final config = <String, dynamic>{
      'name': name,
      'type': 'vmess',
      'server': server,
      'port': uri.port,
      'uuid': uuid,
      'alterId': 0,
      'cipher': 'auto',
      'udp': true,
      'xudp': true,
      'tls': false,
      'skip-cert-verify': false,
      'network': network,
    };

    final security = (query['security'] ?? '').toLowerCase();
    if (security.endsWith('tls') || security == 'reality') {
      config['tls'] = true;
      config['client-fingerprint'] = query['fp']?.isNotEmpty == true
          ? query['fp']
          : 'chrome';
      final alpn = _parseAlpn(query['alpn']);
      if (alpn.isNotEmpty) {
        config['alpn'] = alpn;
      }
      if (query['pcs']?.isNotEmpty == true) {
        config['fingerprint'] = query['pcs'];
      }
    }
    if (query['sni']?.isNotEmpty == true) {
      config['servername'] = query['sni'];
    }
    if (query['pbk']?.isNotEmpty == true) {
      config['reality-opts'] = {
        'public-key': query['pbk'],
        'short-id': query['sid'] ?? '',
      };
    }

    final packetEncoding = query['packetEncoding']?.toLowerCase() ?? '';
    switch (packetEncoding) {
      case 'none':
        break;
      case 'packet':
        config['packet-addr'] = true;
      default:
        config['xudp'] = true;
    }

    _applyVmessNetworkOpts(
      config,
      network,
      query['host'] ?? '',
      query['path'] ?? '',
      serviceName: query['serviceName'] ?? '',
      mode: query['mode'] ?? '',
      extra: query['extra'] ?? '',
    );

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'vmess',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  void _applyVmessNetworkOpts(
    Map<String, dynamic> config,
    String network,
    String host,
    String path, {
    String serviceName = '',
    String mode = '',
    String extra = '',
  }) {
    switch (network) {
      case 'http':
        final headers = <String, dynamic>{};
        if (host.isNotEmpty) {
          headers['Host'] = [host];
        }
        config['http-opts'] = {
          'path': path.isNotEmpty ? [path] : ['/'],
          'headers': headers,
        };
      case 'h2':
        config['h2-opts'] = {
          'path': path.isNotEmpty ? path : '/',
          if (host.isNotEmpty) 'host': [host],
        };
      case 'ws':
      case 'httpupgrade':
        final wsOpts = <String, dynamic>{
          'path': path.isNotEmpty ? path : '/',
          'headers': <String, dynamic>{if (host.isNotEmpty) 'Host': host},
        };
        if (path.isNotEmpty) {
          final pathUrl = Uri.tryParse(path);
          if (pathUrl != null) {
            final ed = pathUrl.queryParameters['ed'];
            if (ed != null && int.tryParse(ed) != null) {
              if (network == 'ws') {
                wsOpts['max-early-data'] = int.parse(ed);
                wsOpts['early-data-header-name'] = 'Sec-WebSocket-Protocol';
              } else {
                wsOpts['v2ray-http-upgrade-fast-open'] = true;
              }
            }
            final eh = pathUrl.queryParameters['eh'];
            if (eh != null && eh.isNotEmpty) {
              wsOpts['early-data-header-name'] = eh;
            }
          }
        }
        config['ws-opts'] = wsOpts;
      case 'grpc':
        config['grpc-opts'] = {
          'grpc-service-name': serviceName.isNotEmpty ? serviceName : path,
        };
      case 'xhttp':
        final xhttpOpts = <String, dynamic>{
          if (path.isNotEmpty) 'path': path,
          if (host.isNotEmpty) 'host': host,
          if (mode.isNotEmpty) 'mode': mode,
        };
        if (extra.isNotEmpty) {
          try {
            final extraMap = jsonDecode(extra) as Map<String, dynamic>;
            xhttpOpts.addAll(extraMap);
          } catch (_) {}
        }
        config['xhttp-opts'] = xhttpOpts;
    }
  }

  LocalProxyParseResult _parseSsr(String raw) {
    final body = raw.substring('ssr://'.length);
    final decoded = _tryDecodeBase64(body);
    if (decoded == null) {
      return LocalProxyParseResult(raw: raw, error: 'Invalid SSR base64');
    }
    final sepIndex = decoded.indexOf('/?');
    if (sepIndex == -1) {
      return LocalProxyParseResult(raw: raw, error: 'Invalid SSR URI');
    }
    final before = decoded.substring(0, sepIndex);
    final after = decoded.substring(sepIndex + 2);
    final parts = before.split(':');
    if (parts.length != 6) {
      return LocalProxyParseResult(raw: raw, error: 'Invalid SSR URI');
    }

    final server = parts[0];
    final port = parts[1];
    final protocol = parts[2];
    final method = parts[3];
    final obfs = parts[4];
    final password = _decodeUrlSafeBase64(parts[5]);

    final query = Uri.splitQueryString(after);
    final remarks = _decodeUrlSafeBase64(query['remarks'] ?? '');
    final obfsParam = _decodeUrlSafeBase64(query['obfsparam'] ?? '');
    final protocolParam = _decodeUrlSafeBase64(query['protoparam'] ?? '');
    final name = _buildName(remarks.isNotEmpty ? remarks : null, 'ssr', server);

    final config = <String, dynamic>{
      'name': name,
      'type': 'ssr',
      'server': server,
      'port': port,
      'cipher': method,
      'password': password,
      'protocol': protocol,
      'obfs': obfs,
      'udp': true,
    };
    if (obfsParam.isNotEmpty) {
      config['obfs-param'] = obfsParam;
    }
    if (protocolParam.isNotEmpty) {
      config['protocol-param'] = protocolParam;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'ssr',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseHysteria(Uri uri, String raw) {
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Hysteria server is empty');
    }
    final port = _parsePortOrDefault(
      uri.port == 0 ? null : uri.port.toString(),
      443,
    );
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);
    final name = _buildName(fragment, 'hysteria', server);

    var up = query['up'] ?? '';
    var down = query['down'] ?? '';
    if (up.isEmpty) up = query['upmbps'] ?? '';
    if (down.isEmpty) down = query['downmbps'] ?? '';

    final config = <String, dynamic>{
      'name': name,
      'type': 'hysteria',
      'server': server,
      'port': port,
      'sni': query['peer'] ?? '',
      'obfs': query['obfs'] ?? '',
      'auth_str': query['auth'] ?? '',
      'protocol': query['protocol'] ?? '',
      'up': up,
      'down': down,
      'skip-cert-verify': _parseBoolQuery(query['insecure']),
    };
    final alpn = _parseAlpn(query['alpn']);
    if (alpn.isNotEmpty) {
      config['alpn'] = alpn;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'hysteria',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseHysteria2(Uri uri, String raw, String scheme) {
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Hysteria2 server is empty',
      );
    }
    final port = _parsePortOrDefault(
      uri.port == 0 ? null : uri.port.toString(),
      443,
    );
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);
    final name = _buildName(fragment, 'hysteria2', server);

    var password = uri.userInfo;
    final colonIndex = password.indexOf(':');
    if (colonIndex != -1) {
      password = password.substring(colonIndex + 1);
    }

    final config = <String, dynamic>{
      'name': name,
      'type': 'hysteria2',
      'server': server,
      'port': port,
      'password': password,
      'sni': query['sni'] ?? '',
      'obfs': query['obfs'] ?? '',
      'obfs-password': query['obfs-password'] ?? '',
      'fingerprint': query['pinSHA256'] ?? '',
      'down': query['down'] ?? '',
      'up': query['up'] ?? '',
      'skip-cert-verify': _parseBoolQuery(query['insecure']),
    };
    final alpn = _parseAlpn(query['alpn']);
    if (alpn.isNotEmpty) {
      config['alpn'] = alpn;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'hysteria2',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseTUIC(Uri uri, String raw) {
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'TUIC server is empty');
    }
    if (uri.port == 0) {
      return LocalProxyParseResult(raw: raw, error: 'TUIC port is empty');
    }
    final query = uri.queryParameters;
    final fragment = _decodeFragment(uri.fragment);
    final name = _buildName(fragment, 'tuic', server);

    final config = <String, dynamic>{
      'name': name,
      'type': 'tuic',
      'server': server,
      'port': uri.port,
      'udp': true,
    };

    final userInfo = uri.userInfo;
    final colonIndex = userInfo.indexOf(':');
    if (colonIndex != -1) {
      config['uuid'] = userInfo.substring(0, colonIndex);
      config['password'] = userInfo.substring(colonIndex + 1);
    } else {
      config['token'] = userInfo;
    }

    if (query['congestion_control']?.isNotEmpty == true) {
      config['congestion-controller'] = query['congestion_control'];
    }
    final alpn = _parseAlpn(query['alpn']);
    if (alpn.isNotEmpty) {
      config['alpn'] = alpn;
    }
    if (query['sni']?.isNotEmpty == true) {
      config['sni'] = query['sni'];
    }
    if (query['disable_sni'] == '1') {
      config['disable-sni'] = true;
    }
    if (query['udp_relay_mode']?.isNotEmpty == true) {
      config['udp-relay-mode'] = query['udp_relay_mode'];
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'tuic',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseSocksOrHttp(Uri uri, String raw, String scheme) {
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Server is empty');
    }
    if (uri.port == 0) {
      return LocalProxyParseResult(raw: raw, error: 'Port is empty');
    }
    final fragment = _decodeFragment(uri.fragment);
    final name = _buildName(fragment, scheme, server);

    final type = ['socks', 'socks5', 'socks5h'].contains(scheme)
        ? 'socks5'
        : 'http';
    var username = '';
    var password = '';
    if (uri.userInfo.isNotEmpty) {
      final decoded = _tryDecodeBase64(uri.userInfo);
      if (decoded != null && decoded.contains(':')) {
        final idx = decoded.indexOf(':');
        username = decoded.substring(0, idx);
        password = decoded.substring(idx + 1);
      } else if (uri.userInfo.contains(':')) {
        final idx = uri.userInfo.indexOf(':');
        username = uri.userInfo.substring(0, idx);
        password = uri.userInfo.substring(idx + 1);
      } else {
        username = uri.userInfo;
      }
    }

    final config = <String, dynamic>{
      'name': name,
      'type': type,
      'server': server,
      'port': uri.port,
      'username': username,
      'password': password,
      'skip-cert-verify': true,
    };
    if (scheme == 'https') {
      config['tls'] = true;
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: type,
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  LocalProxyParseResult _parseMierus(Uri uri, String raw) {
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(raw: raw, error: 'Mieru server is empty');
    }
    final query = uri.queryParametersAll;
    final fragment = _decodeFragment(uri.fragment);

    var baseName = fragment ?? '';
    if (baseName.isEmpty) baseName = query['profile']?.firstOrNull ?? '';
    if (baseName.isEmpty) baseName = server;

    final portList = query['port'];
    final protocolList = query['protocol'];
    if (portList == null ||
        protocolList == null ||
        portList.isEmpty ||
        portList.length != protocolList.length) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Invalid mierus port/protocol',
      );
    }

    String username = uri.userInfo;
    String password = '';
    final colonIndex = username.indexOf(':');
    if (colonIndex != -1) {
      password = username.substring(colonIndex + 1);
      username = username.substring(0, colonIndex);
    }
    final multiplexing = query['multiplexing']?.firstOrNull ?? '';
    final handshakeMode = query['handshake-mode']?.firstOrNull ?? '';
    final trafficPattern = query['traffic-pattern']?.firstOrNull ?? '';

    final port = portList.first;
    final protocol = protocolList.first;
    final name = '$baseName:$port/$protocol';

    final config = <String, dynamic>{
      'name': name,
      'type': 'mieru',
      'server': server,
      'transport': protocol,
      'udp': true,
      'username': username,
      'password': password,
    };
    if (port.contains('-')) {
      config['port-range'] = port;
    } else {
      final portNum = int.tryParse(port);
      if (portNum == null) {
        return LocalProxyParseResult(raw: raw, error: 'Invalid mierus port');
      }
      config['port'] = portNum;
    }
    if (multiplexing.isNotEmpty) config['multiplexing'] = multiplexing;
    if (handshakeMode.isNotEmpty) config['handshake-mode'] = handshakeMode;
    if (trafficPattern.isNotEmpty) config['traffic-pattern'] = trafficPattern;

    final warnings = <String>[];
    if (portList.length > 1) {
      warnings.add('Only the first port/protocol pair is imported');
    }

    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: name,
        type: 'mieru',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      warnings: warnings,
    );
  }
}

const localProxyParser = LocalProxyParser();
