part of 'local_proxy_edit_page.dart';

mixin _LocalProxyEditState on State<LocalProxyEditPage> {
  late String _type;
  late final TextEditingController _nameController;
  late final TextEditingController _serverController;
  late final TextEditingController _portController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _cipherController;
  late final TextEditingController _uuidController;
  late final TextEditingController _sniController;
  late final TextEditingController _keyController;
  late final TextEditingController _alpnController;
  late final TextEditingController _clientFingerprintController;
  late final TextEditingController _fingerprintController;
  late final TextEditingController _certificateController;
  late final TextEditingController _privateKeyController;
  late final TextEditingController _privateKeyPassphraseController;
  late final TextEditingController _hostKeyController;
  late final TextEditingController _hostKeyAlgorithmsController;
  late final TextEditingController _echConfigController;
  late final TextEditingController _echQueryServerNameController;
  late final TextEditingController _idleSessionCheckIntervalController;
  late final TextEditingController _idleSessionTimeoutController;
  late final TextEditingController _minIdleSessionController;
  late final TextEditingController _pinController;
  late final TextEditingController _dialerProxyController;
  late final TextEditingController _congestionControllerController;
  late final TextEditingController _cwndController;
  late final TextEditingController _obfsController;
  late final TextEditingController _obfsPasswordController;
  late final TextEditingController _hysteria2UpController;
  late final TextEditingController _hysteria2DownController;
  late final TextEditingController _encryptionController;
  late final TextEditingController _realityPublicKeyController;
  late final TextEditingController _realityShortIdController;
  late final TextEditingController _wsPathController;
  late final TextEditingController _wsHostController;
  late final TextEditingController _maxEarlyDataController;
  late final TextEditingController _earlyDataHeaderNameController;
  late final TextEditingController _grpcServiceNameController;
  late final TextEditingController _grpcUserAgentController;
  late final TextEditingController _httpPathController;
  late final TextEditingController _httpHostController;
  late final TextEditingController _h2PathController;
  late final TextEditingController _h2HostController;
  late final TextEditingController _xhttpPathController;
  late final TextEditingController _xhttpHostController;
  late final TextEditingController _xhttpHeadersController;
  late final TextEditingController _networkNameController;
  late final TextEditingController _networkSecretController;
  late final TextEditingController _hostnameController;
  late final TextEditingController _overlayIpv4Controller;
  late final TextEditingController _peersController;
  late final TextEditingController _listenersController;
  late final TextEditingController _mappedListenersController;
  late final TextEditingController _exitNodesController;
  late final TextEditingController _proxyNetworksController;
  late final TextEditingController _instanceNameController;
  late final TextEditingController _stateDirController;
  late final TextEditingController _encryptionAlgorithmController;
  late final TextEditingController _mtuController;
  late final TextEditingController _tldDnsZoneController;
  late final TextEditingController _localPrivateKeyController;
  late final TextEditingController _localPublicKeyController;
  late final TextEditingController _interfaceNameController;
  late final TextEditingController _routingMarkController;
  late final TextEditingController _paddingMinController;
  late final TextEditingController _paddingMaxController;
  late final TextEditingController _customTableController;
  late final TextEditingController _customTablesController;
  late final TextEditingController _httpMaskHostController;
  late final TextEditingController _pathRootController;

  late bool _tls;
  late bool _udp;
  late bool _udpWasSpecified;
  bool _udpTouched = false;
  late bool _dhcp;
  late bool _noListener;
  late bool _acceptDns;
  late bool _enableExitNode;
  late bool _enableEncryption;
  late bool _privateMode;
  late bool _latencyFirst;
  late bool _disableP2p;
  late bool _enableKcpProxy;
  late bool _disableKcpInput;
  late bool _enableQuicProxy;
  late bool _disableQuicInput;
  late bool _secureMode;
  late String _ipVersion;
  late bool _skipCertVerify;
  late bool _echEnabled;
  late bool _morph;
  late bool _supportX25519Mlkem768;
  late bool _v2rayHttpUpgrade;
  late bool _v2rayHttpUpgradeFastOpen;
  late bool _xhttpAdvancedExpanded;
  late String _nowhereNet;
  late String _nowhereCipher;
  late String _nowhereGrade;
  late String _nowhereUDPMode;
  late String _sudokuAeadMethod;
  late String _sudokuTableType;
  late String _sudokuMultiplex;
  late String _httpMaskMode;
  late bool _enablePureDownlink;
  late bool _httpMask;
  late bool _httpMaskTls;

  late String _network;
  late String _security;
  late String _flow;
  late String _packetEncoding;
  late String _httpMethod;
  late String _xhttpMode;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final proxy = widget.proxy;
    final config = proxy?.config ?? {};
    _initIdentity(proxy, config);
    _initTransport(config);
    _initEasyTier(config);
    _initOptions(config);
  }

  void _initIdentity(LocalProxy? proxy, Map<String, dynamic> config) {
    final proxy = widget.proxy;
    final config = proxy?.config ?? {};
    _type = proxy?.type ?? widget.initialType ?? 'ss';
    _nameController = TextEditingController(text: proxy?.name ?? '');
    _serverController = TextEditingController(
      text: config['server']?.toString() ?? '',
    );
    _portController = TextEditingController(
      text: config['port']?.toString() ?? '',
    );
    _usernameController = TextEditingController(
      text: config['username']?.toString() ?? '',
    );
    _passwordController = TextEditingController(
      text: config['password']?.toString() ?? '',
    );
    _cipherController = TextEditingController(
      text: config['cipher']?.toString() ?? 'aes-256-gcm',
    );
    _uuidController = TextEditingController(
      text: config['uuid']?.toString() ?? '',
    );
    _sniController = TextEditingController(
      text: (config['servername'] ?? config['sni'])?.toString() ?? '',
    );
    final nowherePassword = config['password']?.toString() ?? '';
    _keyController = TextEditingController(
      text: nowherePassword.isNotEmpty
          ? nowherePassword
          : config['key']?.toString() ?? '',
    );
    _paddingMinController = TextEditingController(
      text: config['padding-min']?.toString() ?? '',
    );
    _paddingMaxController = TextEditingController(
      text: config['padding-max']?.toString() ?? '',
    );
    _customTableController = TextEditingController(
      text: config['custom-table']?.toString() ?? '',
    );
    _customTablesController = TextEditingController(
      text: _listToLines(config['custom-tables']),
    );
    _httpMaskHostController = TextEditingController(
      text: config['http-mask-host']?.toString() ?? '',
    );
    _pathRootController = TextEditingController(
      text: config['path-root']?.toString() ?? '',
    );
    _initTlsAndDialer(config);
    _obfsController = TextEditingController(
      text: config['obfs']?.toString() ?? '',
    );
    _obfsPasswordController = TextEditingController(
      text: config['obfs-password']?.toString() ?? '',
    );
    _hysteria2UpController = TextEditingController(
      text: config['up']?.toString() ?? '',
    );
    _hysteria2DownController = TextEditingController(
      text: config['down']?.toString() ?? '',
    );
    _encryptionController = TextEditingController(
      text: config['encryption']?.toString() ?? '',
    );
  }

  void _initTlsAndDialer(Map<String, dynamic> config) {
    _alpnController = TextEditingController(
      text: _alpnToString(config['alpn']),
    );
    _clientFingerprintController = TextEditingController(
      text: config['client-fingerprint']?.toString() ?? '',
    );
    _fingerprintController = TextEditingController(
      text: config['fingerprint']?.toString() ?? '',
    );
    _certificateController = TextEditingController(
      text: config['certificate']?.toString() ?? '',
    );
    _privateKeyController = TextEditingController(
      text:
          _sshConfigValue(config, 'private-key', 'privateKey')?.toString() ??
          '',
    );
    _privateKeyPassphraseController = TextEditingController(
      text:
          _sshConfigValue(
            config,
            'private-key-passphrase',
            'privateKeyPassphrase',
          )?.toString() ??
          '',
    );
    _hostKeyController = TextEditingController(
      text: _listToLines(_sshConfigValue(config, 'host-key', 'hostKey')),
    );
    _hostKeyAlgorithmsController = TextEditingController(
      text: _listToLines(
        _sshConfigValue(config, 'host-key-algorithms', 'hostKeyAlgorithms'),
      ),
    );
    final echOpts = config['ech-opts'] as Map?;
    _echEnabled = echOpts?['enable'] == true;
    _echConfigController = TextEditingController(
      text: echOpts?['config']?.toString() ?? '',
    );
    _echQueryServerNameController = TextEditingController(
      text: echOpts?['query-server-name']?.toString() ?? '',
    );
    _idleSessionCheckIntervalController = TextEditingController(
      text: config['idle-session-check-interval']?.toString() ?? '',
    );
    _idleSessionTimeoutController = TextEditingController(
      text: config['idle-session-timeout']?.toString() ?? '',
    );
    _minIdleSessionController = TextEditingController(
      text: config['min-idle-session']?.toString() ?? '',
    );
    _pinController = TextEditingController(
      text: config['pin']?.toString() ?? '',
    );
    _dialerProxyController = TextEditingController(
      text: config['dialer-proxy']?.toString() ?? '',
    );
    _congestionControllerController = TextEditingController(
      text: config['congestion-controller']?.toString() ?? '',
    );
    _cwndController = TextEditingController(
      text: config['cwnd']?.toString() ?? '',
    );
  }

  void _initTransport(Map<String, dynamic> config) {
    final realityOpts = config['reality-opts'] as Map? ?? {};
    _realityPublicKeyController = TextEditingController(
      text: realityOpts['public-key']?.toString() ?? '',
    );
    _realityShortIdController = TextEditingController(
      text: realityOpts['short-id']?.toString() ?? '',
    );
    _supportX25519Mlkem768 = realityOpts['support-x25519mlkem768'] == true;

    final wsOpts = config['ws-opts'] as Map? ?? {};
    final wsHeaders = wsOpts['headers'] as Map? ?? {};
    _wsPathController = TextEditingController(
      text: wsOpts['path']?.toString() ?? '',
    );
    _wsHostController = TextEditingController(
      text: (wsHeaders['Host'] ?? wsHeaders['host'])?.toString() ?? '',
    );
    _maxEarlyDataController = TextEditingController(
      text: wsOpts['max-early-data']?.toString() ?? '',
    );
    _earlyDataHeaderNameController = TextEditingController(
      text: wsOpts['early-data-header-name']?.toString() ?? '',
    );
    _v2rayHttpUpgrade = wsOpts['v2ray-http-upgrade'] == true;
    _v2rayHttpUpgradeFastOpen = wsOpts['v2ray-http-upgrade-fast-open'] == true;

    final grpcOpts = config['grpc-opts'] as Map? ?? {};
    _grpcServiceNameController = TextEditingController(
      text: grpcOpts['grpc-service-name']?.toString() ?? '',
    );
    _grpcUserAgentController = TextEditingController(
      text: grpcOpts['grpc-user-agent']?.toString() ?? '',
    );

    final httpOpts = config['http-opts'] as Map? ?? {};
    final httpHeaders = httpOpts['headers'] as Map? ?? {};
    final httpHost = httpHeaders['Host'] ?? httpHeaders['host'];
    _httpMethod = httpOpts['method']?.toString() ?? 'GET';
    if (!_httpMethods.contains(_httpMethod)) {
      _httpMethod = 'GET';
    }
    _httpPathController = TextEditingController(
      text: _listOrString(httpOpts['path']),
    );
    _httpHostController = TextEditingController(text: _listOrString(httpHost));

    final h2Opts = config['h2-opts'] as Map? ?? {};
    _h2PathController = TextEditingController(
      text: h2Opts['path']?.toString() ?? '',
    );
    _h2HostController = TextEditingController(
      text: _listOrString(h2Opts['host']),
    );

    final xhttpOpts = config['xhttp-opts'] as Map? ?? {};
    _xhttpPathController = TextEditingController(
      text: xhttpOpts['path']?.toString() ?? '',
    );
    _xhttpHostController = TextEditingController(
      text: xhttpOpts['host']?.toString() ?? '',
    );
    _xhttpMode = xhttpOpts['mode']?.toString() ?? '';
    if (!_xhttpModes.contains(_xhttpMode)) {
      _xhttpMode = '';
    }
    final xhttpHeaders = xhttpOpts['headers'] as Map?;
    _xhttpHeadersController = TextEditingController(
      text: xhttpHeaders == null
          ? ''
          : xhttpHeaders.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
    );
    _xhttpAdvancedExpanded = false;

    _tls = config['tls'] == true;
  }

  void _initEasyTier(Map<String, dynamic> config) {
    _tls = config['tls'] == true;
    _networkNameController = TextEditingController(
      text: config['network-name']?.toString() ?? '',
    );
    _networkSecretController = TextEditingController(
      text: config['network-secret']?.toString() ?? '',
    );
    _hostnameController = TextEditingController(
      text: config['hostname']?.toString() ?? '',
    );
    _overlayIpv4Controller = TextEditingController(
      text: config['ipv4']?.toString() ?? '',
    );
    _peersController = TextEditingController(
      text: _listToLines(config['peers']),
    );
    _listenersController = TextEditingController(
      text: _listToLines(config['listeners']),
    );
    _mappedListenersController = TextEditingController(
      text: _listToLines(config['mapped-listeners']),
    );
    _exitNodesController = TextEditingController(
      text: _listToLines(config['exit-nodes']),
    );
    _proxyNetworksController = TextEditingController(
      text: _listToLines(config['proxy-networks']),
    );
    _instanceNameController = TextEditingController(
      text: config['instance-name']?.toString() ?? '',
    );
    _stateDirController = TextEditingController(
      text: config['state-dir']?.toString() ?? '',
    );
    _encryptionAlgorithmController = TextEditingController(
      text: config['encryption-algorithm']?.toString() ?? '',
    );
    _mtuController = TextEditingController(
      text: config['mtu']?.toString() ?? '',
    );
    _tldDnsZoneController = TextEditingController(
      text: config['tld-dns-zone']?.toString() ?? '',
    );
    _localPrivateKeyController = TextEditingController(
      text: config['local-private-key']?.toString() ?? '',
    );
    _localPublicKeyController = TextEditingController(
      text: config['local-public-key']?.toString() ?? '',
    );
    _interfaceNameController = TextEditingController(
      text: config['interface-name']?.toString() ?? '',
    );
    _routingMarkController = TextEditingController(
      text: config['routing-mark']?.toString() ?? '',
    );
    _dhcp = config['dhcp'] == true;
    _noListener = _configFlag(config, 'no-listener', defaultValue: true);
    _acceptDns = config['accept-dns'] == true;
    _enableExitNode = config['enable-exit-node'] == true;
    _enableEncryption = _configFlag(
      config,
      'enable-encryption',
      defaultValue: true,
    );
    _privateMode = config['private-mode'] == true;
    _latencyFirst = config['latency-first'] == true;
    _disableP2p = config['disable-p2p'] == true;
    _enableKcpProxy = config['enable-kcp-proxy'] == true;
    _disableKcpInput = config['disable-kcp-input'] == true;
    _enableQuicProxy = config['enable-quic-proxy'] == true;
    _disableQuicInput = config['disable-quic-input'] == true;
    _secureMode = config['secure-mode'] == true;
    _ipVersion = config['ip-version']?.toString() ?? '';
    if (!_easytierIpVersions.contains(_ipVersion)) {
      _ipVersion = '';
    }
  }

  void _initOptions(Map<String, dynamic> config) {
    final hasReality =
        config['reality-opts'] is Map &&
        (config['reality-opts'] as Map).isNotEmpty;
    _udpWasSpecified = config.containsKey('udp');
    _udp = _udpWasSpecified
        ? config['udp'] == true
        : _type != 'socks5' && _type != 'easytier';
    _skipCertVerify = config['skip-cert-verify'] == true;
    _nowhereNet = _nowhereNetFromConfig(config);
    _nowhereCipher = _nowhereCipherFromConfig(config);
    _nowhereGrade = _nowhereGradeFromConfig(config);
    _nowhereUDPMode = _nowhereUDPModeFromConfig(config);
    _sudokuAeadMethod = config['aead-method']?.toString() ?? '';
    if (!_sudokuAeadMethods.contains(_sudokuAeadMethod)) {
      _sudokuAeadMethod = _sudokuAeadMethods.first;
    }
    _sudokuTableType = config['table-type']?.toString() ?? '';
    if (!_sudokuTableTypes.contains(_sudokuTableType)) {
      _sudokuTableType = _sudokuTableTypes.first;
    }
    _sudokuMultiplex = config['multiplex']?.toString() ?? '';
    if (!_sudokuMultiplexModes.contains(_sudokuMultiplex)) {
      _sudokuMultiplex = _sudokuMultiplexModes.first;
    }
    _httpMaskMode = config['http-mask-mode']?.toString() ?? '';
    if (!_sudokuHttpMaskModes.contains(_httpMaskMode)) {
      _httpMaskMode = _sudokuHttpMaskModes.first;
    }
    _enablePureDownlink = config['enable-pure-downlink'] == true;
    _httpMask = config['http-mask'] == true;
    _httpMaskTls = config['http-mask-tls'] == true;
    _morph = config['morph'] == null || _isNowhereEnabledFlag(config['morph']);
    _network = config['network']?.toString() ?? 'tcp';
    if (!_networks.contains(_network)) {
      _network = 'tcp';
    }
    if (hasReality) {
      _security = 'reality';
      _tls = true;
    } else if (_tls) {
      _security = 'tls';
    } else {
      _security = 'none';
    }
    _flow = config['flow']?.toString() ?? '';
    if (!_vlessFlows.contains(_flow)) {
      _flow = '';
    }
    _packetEncoding = config['packet-encoding']?.toString() ?? '';
    if (config['xudp'] == true) {
      _packetEncoding = 'xudp';
    } else if (config['packet-addr'] == true) {
      _packetEncoding = 'packet';
    }
    if (!_packetEncodings.contains(_packetEncoding)) {
      _packetEncoding = '';
    }
  }

  String _nowhereNetFromConfig(Map<String, dynamic> config) {
    final net = config['net'];
    final value = net is String ? net : '';
    if (value == 'tcp' || value == 'udp') return value;
    return 'tcp';
  }

  String _nowhereCipherFromConfig(Map<String, dynamic> config) {
    final cipher = config['cipher'];
    final value = cipher is String ? cipher : '';
    if (_nowhereCiphers.contains(value)) return value;
    return 'aes';
  }

  String _nowhereGradeFromConfig(Map<String, dynamic> config) {
    final grade = config['grade'];
    final value = grade is String ? grade : '';
    if (_nowhereGrades.contains(value)) return value;
    return 'core';
  }

  String _nowhereUDPModeFromConfig(Map<String, dynamic> config) {
    final udpMode = config['udp-mode'];
    final value = udpMode is String ? udpMode : '';
    if (_nowhereUDPModes.contains(value)) return value;
    return 'socket';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _serverController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _cipherController.dispose();
    _uuidController.dispose();
    _sniController.dispose();
    _keyController.dispose();
    _alpnController.dispose();
    _clientFingerprintController.dispose();
    _fingerprintController.dispose();
    _certificateController.dispose();
    _privateKeyController.dispose();
    _privateKeyPassphraseController.dispose();
    _hostKeyController.dispose();
    _hostKeyAlgorithmsController.dispose();
    _echConfigController.dispose();
    _echQueryServerNameController.dispose();
    _idleSessionCheckIntervalController.dispose();
    _idleSessionTimeoutController.dispose();
    _minIdleSessionController.dispose();
    _pinController.dispose();
    _dialerProxyController.dispose();
    _congestionControllerController.dispose();
    _cwndController.dispose();
    _obfsController.dispose();
    _obfsPasswordController.dispose();
    _hysteria2UpController.dispose();
    _hysteria2DownController.dispose();
    _encryptionController.dispose();
    _realityPublicKeyController.dispose();
    _realityShortIdController.dispose();
    _wsPathController.dispose();
    _wsHostController.dispose();
    _maxEarlyDataController.dispose();
    _earlyDataHeaderNameController.dispose();
    _grpcServiceNameController.dispose();
    _grpcUserAgentController.dispose();
    _httpPathController.dispose();
    _httpHostController.dispose();
    _h2PathController.dispose();
    _h2HostController.dispose();
    _xhttpPathController.dispose();
    _xhttpHostController.dispose();
    _xhttpHeadersController.dispose();
    _networkNameController.dispose();
    _networkSecretController.dispose();
    _hostnameController.dispose();
    _overlayIpv4Controller.dispose();
    _peersController.dispose();
    _listenersController.dispose();
    _mappedListenersController.dispose();
    _exitNodesController.dispose();
    _proxyNetworksController.dispose();
    _instanceNameController.dispose();
    _stateDirController.dispose();
    _encryptionAlgorithmController.dispose();
    _mtuController.dispose();
    _tldDnsZoneController.dispose();
    _localPrivateKeyController.dispose();
    _localPublicKeyController.dispose();
    _interfaceNameController.dispose();
    _routingMarkController.dispose();
    _paddingMinController.dispose();
    _paddingMaxController.dispose();
    _customTableController.dispose();
    _customTablesController.dispose();
    _httpMaskHostController.dispose();
    _pathRootController.dispose();
    super.dispose();
  }

  String _alpnToString(dynamic value) {
    if (value == null) return '';
    if (value is List) return value.join(', ');
    return value.toString();
  }

  String _listOrString(dynamic value) {
    if (value == null) return '';
    if (value is List) {
      return value.map((e) => e.toString()).join(', ');
    }
    return value.toString();
  }

  String _listToLines(dynamic value) {
    if (value == null) return '';
    if (value is List) {
      return value.map((e) => e.toString()).join('\n');
    }
    return value.toString();
  }

  dynamic _sshConfigValue(
    Map<String, dynamic> config,
    String canonicalKey,
    String legacyKey,
  ) {
    if (_type != 'ssh' || config.containsKey(canonicalKey)) {
      return config[canonicalKey];
    }
    return config[legacyKey];
  }

  List<String> _splitLines(String text, {bool preserveSpaces = false}) {
    return const LineSplitter()
        .convert(text)
        .map((line) => preserveSpaces ? line : line.trim())
        .where((line) => line.trim().isNotEmpty)
        .toList();
  }

  List<String> _splitCsv(String text) {
    return text
        .split(RegExp(r'[,，\s]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Map<String, String> _parseHeaders(String text) {
    final headers = <String, String>{};
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final idx = trimmed.indexOf(':');
      if (idx <= 0) continue;
      headers[trimmed.substring(0, idx).trim()] = trimmed
          .substring(idx + 1)
          .trim();
    }
    return headers;
  }

  int? get _port {
    final value = int.tryParse(_portController.text);
    if (value == null || value < 1 || value > 65535) return null;
    return value;
  }

  int? _intOrNull(String text) {
    if (text.trim().isEmpty) return null;
    return int.tryParse(text.trim());
  }

  bool _isValidNonNegativeInteger(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return true;
    final value = int.tryParse(text);
    return value != null && value >= 0;
  }

  bool _isNowhereEnabledFlag(dynamic value) =>
      value == true || value == 1 || value == '1';

  bool _isNowhere3ServiceKey(String value) =>
      RegExp(r'^[0-9a-f]{32}$').hasMatch(value);

  bool _isValidOptionalInteger(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return true;
    return int.tryParse(text) != null;
  }

  bool _configFlag(
    Map<String, dynamic> config,
    String key, {
    required bool defaultValue,
  }) {
    if (!config.containsKey(key)) {
      return defaultValue;
    }
    return config[key] == true;
  }

  bool _isValidIpv4Cidr(String value) {
    final parts = value.split('/');
    if (parts.length != 2) {
      return false;
    }
    final prefix = int.tryParse(parts[1]);
    if (prefix == null || prefix < 0 || prefix > 32) {
      return false;
    }
    final octets = parts[0].split('.');
    if (octets.length != 4) {
      return false;
    }
    for (final octet in octets) {
      final number = int.tryParse(octet);
      if (number == null || number < 0 || number > 255) {
        return false;
      }
    }
    return true;
  }

  bool get _isTransportProtocol => _type == 'vless' || _type == 'trojan';

  Set<String> _controlledFieldsForType(String type) {
    return _controlledFieldsByType[type] ?? const <String>{};
  }
}
