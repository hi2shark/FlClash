import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:fl_clash/models/local_proxy.dart';

part 'local_proxy_parser_protocols.dart';
part 'local_proxy_parser_legacy.dart';

class LocalProxyParseResult {
  final LocalProxy? proxy;
  final String raw;
  final String? error;
  final String? errorCode;
  final List<String> warnings;

  const LocalProxyParseResult({
    this.proxy,
    required this.raw,
    this.error,
    this.errorCode,
    this.warnings = const [],
  });
}

mixin _LocalProxyParserBase {
  LocalProxyParseResult _parseNowhere(Uri uri, String raw);
  LocalProxyParseResult _parseVmess(Uri uri, String raw);
  LocalProxyParseResult _parseSsr(String raw);
  LocalProxyParseResult _parseHysteria(Uri uri, String raw);
  LocalProxyParseResult _parseHysteria2(Uri uri, String raw, String scheme);
  LocalProxyParseResult _parseTUIC(Uri uri, String raw);
  LocalProxyParseResult _parseSocksOrHttp(Uri uri, String raw, String scheme);
  LocalProxyParseResult _parseMierus(Uri uri, String raw);
  void _applyVmessNetworkOpts(
    Map<String, dynamic> config,
    String network,
    String host,
    String path, {
    String serviceName = '',
    String mode = '',
    String extra = '',
  });
  List<LocalProxyParseResult> parseMany(String text) {
    final lines = const LineSplitter()
        .convert(text)
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    return lines.map(_parseUri).toList();
  }

  LocalProxyParseResult _parseUri(String raw) {
    final isNowhere = raw.toLowerCase().startsWith('nowhere://');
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
      return LocalProxyParseResult(
        raw: raw,
        error: e.toString(),
        errorCode: isNowhere && (e is FormatException || e is ArgumentError)
            ? 'nowhereInvalid'
            : null,
      );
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

  /// Mirrors Nowhere 3.6's literal-key first-value query parser: keys match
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
}

class LocalProxyParser
    with
        _LocalProxyParserBase,
        _LocalProxyParserProtocols,
        _LocalProxyParserLegacy {
  const LocalProxyParser();
}

const localProxyParser = LocalProxyParser();
