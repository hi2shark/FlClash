part of 'local_proxy_parser.dart';

mixin _LocalProxyParserProtocols on _LocalProxyParserBase {
  static const _nowhereAlpnNw3 = 'nw3';
  static final _nowhereServiceKeyPattern = RegExp(r'^[0-9a-f]{32}$');
  static final _nowhereCertificatePinPattern = RegExp(r'^[0-9a-f]{64}$');
  static const _nowhereNw3QueryKeys = {
    'net',
    'morph',
    'grade',
    'cipher',
    'udp',
    'sni',
    'pin',
    'insecure',
    'alpn',
    'congestion-controller',
    'cwnd',
    'tfo',
  };
  static const _nowhereForbiddenQueryKeys = {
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
    'ech',
    'fp',
  };

  @override
  LocalProxyParseResult _parseNowhere(Uri uri, String raw) {
    final rawUserInfo = _rawUserInfo(raw);
    if (rawUserInfo == null || rawUserInfo.isEmpty) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere 3 key is empty',
        errorCode: 'nowhereInvalid',
      );
    }
    if (rawUserInfo.contains(':')) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere URI must not contain a password component',
        errorCode: 'nowhereInvalid',
      );
    }
    final rawQuery = _rawQueryString(raw);
    late final List<String> versionValues;
    late final List<String> alpnValues;
    try {
      versionValues = _queryValuesPreservingPlus(rawQuery, 'version');
      alpnValues = _queryValuesPreservingPlus(rawQuery, 'alpn');
    } catch (error) {
      if (error is! FormatException && error is! ArgumentError) rethrow;
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere query has invalid percent encoding or UTF-8',
        errorCode: 'nowhereInvalid',
      );
    }
    if (_hasLiteralNowhereQuery(rawQuery, _nowhereForbiddenQueryKeys) ||
        versionValues.contains('nw2')) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere 2 options are not supported; use a Nowhere 3 link',
        errorCode: 'nowhereNw2Unsupported',
      );
    }
    if (alpnValues.isNotEmpty &&
        (alpnValues.length != 1 || alpnValues.first != _nowhereAlpnNw3)) {
      if (alpnValues.length == 1 && alpnValues.first == 'nw2') {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere 2 links are not supported; use a Nowhere 3 link',
          errorCode: 'nowhereNw2Unsupported',
        );
      }
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere ALPN must be nw3; Nowhere 2 links are not supported',
        errorCode: 'nowhereInvalid',
      );
    }
    final password = Uri.decodeComponent(rawUserInfo);
    if (!_nowhereServiceKeyPattern.hasMatch(password)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere 3 key must be exactly 32 lowercase hex characters',
        errorCode: 'nowhereInvalid',
      );
    }
    final server = uri.host;
    if (server.isEmpty) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere server is empty',
        errorCode: 'nowhereInvalid',
      );
    }
    late final int port;
    try {
      if (RegExp(r'@[^/?#]*:0(?:[?#]|$)').hasMatch(raw)) {
        throw const FormatException('Invalid port');
      }
      port = _parsePortOrDefault(
        uri.port == 0 ? null : uri.port.toString(),
        443,
      );
    } on Exception {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere port must be between 1 and 65535',
        errorCode: 'nowhereInvalid',
      );
    }
    final Map<String, String> query;
    try {
      query = _parseNowhereNw3Query(rawQuery, _nowhereNw3QueryKeys);
    } on FormatException {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere query has invalid percent encoding or UTF-8',
        errorCode: 'nowhereInvalid',
      );
    }
    final failure = _validateNowhereQuery(raw, query);
    if (failure != null) return failure;
    return _nowhereResult(
      raw: raw,
      uri: uri,
      server: server,
      port: port,
      password: password,
      query: query,
      alpnValues: alpnValues,
    );
  }

  LocalProxyParseResult? _validateNowhereQuery(
    String raw,
    Map<String, String> query,
  ) {
    LocalProxyParseResult? invalid(
      String key,
      Set<String> values,
      String expected,
    ) {
      final value = query[key];
      if (value != null && !values.contains(value)) {
        return LocalProxyParseResult(
          raw: raw,
          error: 'Nowhere $key must be $expected',
          errorCode: 'nowhereInvalid',
        );
      }
      return null;
    }

    for (final failure in [
      invalid('net', const {'tcp', 'udp'}, 'tcp or udp'),
      invalid('cipher', const {'aes', 'chacha'}, 'aes or chacha'),
      invalid('grade', const {'core', 'full'}, 'core or full'),
      invalid('udp', const {'socket', 'target'}, 'socket or target'),
      invalid('morph', const {'0', '1'}, '0 or 1'),
      invalid('congestion-controller', const {
        '',
        'bbr',
        'cubic',
        'reno',
      }, 'empty, bbr, cubic or reno'),
      invalid('alpn', const {'nw3'}, 'nw3'),
    ]) {
      if (failure != null) return failure;
    }
    final rawPin = query['pin'];
    if (rawPin != null &&
        rawPin.isNotEmpty &&
        rawPin != 'none' &&
        !_nowhereCertificatePinPattern.hasMatch(rawPin)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere pin must be empty, none or 64 lowercase hex characters',
        errorCode: 'nowhereInvalid',
      );
    }
    final rawCwnd = query['cwnd'];
    final cwnd = rawCwnd == null ? null : int.tryParse(rawCwnd);
    if (rawCwnd != null && (cwnd == null || cwnd < 0 || cwnd > 0xffffffff)) {
      return LocalProxyParseResult(
        raw: raw,
        error: 'Nowhere cwnd must be a non-negative 32-bit integer',
        errorCode: 'nowhereInvalid',
      );
    }
    return null;
  }

  LocalProxyParseResult _nowhereResult({
    required String raw,
    required Uri uri,
    required String server,
    required int port,
    required String password,
    required Map<String, String> query,
    required List<String> alpnValues,
  }) {
    final rawPin = query['pin'];
    final rawCwnd = query['cwnd'];
    final cwnd = rawCwnd == null ? null : int.tryParse(rawCwnd);
    final config = <String, dynamic>{
      'name': _buildName(_decodeFragment(uri.fragment), 'nowhere', server),
      'type': 'nowhere',
      'server': server,
      'port': port,
      'password': password,
      'udp': true,
      'net': query['net'] ?? 'tcp',
      'morph': query['morph'] != '0',
      'cipher': query['cipher'] ?? 'aes',
      'grade': query['grade'] ?? 'core',
      'udp-mode': query['udp'] ?? 'socket',
      'sni': query['sni'] == 'none' ? '' : query['sni'] ?? '',
      'pin': rawPin == 'none' ? '' : rawPin ?? '',
      'skip-cert-verify': _parseGoBool(query['insecure'] ?? ''),
      'congestion-controller': query['congestion-controller'] ?? '',
      'cwnd': cwnd ?? 0,
      if (query.containsKey('tfo')) 'tfo': _parseGoBool(query['tfo']!),
      if (alpnValues.isNotEmpty) 'alpn': ['nw3'],
    };
    return LocalProxyParseResult(
      raw: raw,
      proxy: LocalProxy(
        id: -1,
        name: config['name'] as String,
        type: 'nowhere',
        config: config,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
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

  @override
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
}
