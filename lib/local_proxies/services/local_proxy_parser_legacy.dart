part of 'local_proxy_parser.dart';

mixin _LocalProxyParserLegacy on _LocalProxyParserBase {
  @override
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

  @override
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

  @override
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

  @override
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

  @override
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

  @override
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
