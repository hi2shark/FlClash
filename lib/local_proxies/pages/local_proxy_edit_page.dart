import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

const manualProxyTypes = [
  'nowhere',
  'sudoku',
  'anytls',
  'trojan',
  'vless',
  'hysteria2',
  'ss',
  'socks5',
  'ssh',
  'easytier',
];

const _manualProxyTypeSet = {
  'nowhere',
  'sudoku',
  'anytls',
  'trojan',
  'vless',
  'hysteria2',
  'ss',
  'socks5',
  'ssh',
  'easytier',
};

const _ssCiphers = [
  'aes-128-gcm',
  'aes-192-gcm',
  'aes-256-gcm',
  'chacha20-ietf-poly1305',
  'xchacha20-ietf-poly1305',
  '2022-blake3-aes-128-gcm',
  '2022-blake3-aes-256-gcm',
  '2022-blake3-chacha20-poly1305',
  'none',
];

const _networks = ['tcp', 'ws', 'httpupgrade', 'http', 'h2', 'grpc', 'xhttp'];

const _clientFingerprints = [
  '',
  'chrome',
  'firefox',
  'safari',
  'ios',
  'android',
  'edge',
  'random',
];

const _vlessFlows = ['', 'xtls-rprx-vision'];

const _packetEncodings = ['', 'packet', 'xudp'];

const _xhttpModes = ['', 'auto', 'packet-up', 'stream-up', 'stream-one'];

const _httpMethods = ['GET', 'POST', 'PUT', 'HEAD'];

const _nowhereControlledFields = {
  'name',
  'type',
  'server',
  'port',
  'udp',
  'password',
  'key',
  'spec',
  'up',
  'down',
  'network',
  'net',
  'mux',
  'morph',
  'grade',
  'cipher',
  'udp-mode',
  'pool',
  'prewarm-on-start',
  'max-concurrent-dials',
  'warm-backoff-initial',
  'warm-backoff-max',
  'dialer-proxy',
  'sni',
  'alpn',
  'skip-cert-verify',
  'client-fingerprint',
  'fingerprint',
  'pin',
  'certificate',
  'private-key',
  'ech-opts',
  'congestion-controller',
  'cwnd',
  'bbr-profile',
  'reduce-rtt',
  'max-udp-relay-packet-size',
};

const _nowhereVersions = ['nw3', 'nw2'];

const _nowhereCiphers = ['aes', 'chacha'];

const _nowhereGrades = ['core', 'full'];

const _nowhereUDPModes = ['socket', 'target'];

const _sudokuAeadMethods = ['aes-128-gcm', 'chacha20-poly1305', 'none'];

const _sudokuTableTypes = [
  'prefer_ascii',
  'prefer_entropy',
  'up_ascii_down_entropy',
  'up_entropy_down_ascii',
];

const _sudokuMultiplexModes = ['off', 'auto', 'on'];

const _sudokuHttpMaskModes = ['legacy', 'stream', 'poll', 'auto', 'ws'];

const _sudokuControlledFields = {
  'key',
  'aead-method',
  'padding-min',
  'padding-max',
  'table-type',
  'custom-table',
  'custom-tables',
  'enable-pure-downlink',
  'multiplex',
  'http-mask',
  'http-mask-mode',
  'http-mask-tls',
  'http-mask-host',
  'path-root',
};

const _commonControlledFields = {'name', 'type', 'server', 'port', 'udp'};

const _transportControlledFields = {
  'network',
  'net',
  'servername',
  'sni',
  'tls',
  'skip-cert-verify',
  'alpn',
  'client-fingerprint',
  'fingerprint',
  'certificate',
  'private-key',
  'reality-opts',
  'ws-opts',
  'grpc-opts',
  'http-opts',
  'h2-opts',
  'xhttp-opts',
};

const _packetControlledFields = {'packet-encoding', 'xudp', 'packet-addr'};

const _ssControlledFields = {'cipher', 'password'};

const _socks5ControlledFields = {
  'username',
  'password',
  'tls',
  'skip-cert-verify',
  'fingerprint',
  'certificate',
  'private-key',
};

const _sshControlledFields = {
  'username',
  'password',
  'private-key',
  'private-key-passphrase',
  'host-key',
  'host-key-algorithms',
  'privateKey',
  'privateKeyPassphrase',
  'hostKey',
  'hostKeyAlgorithms',
};

const _vlessControlledFields = {
  ..._transportControlledFields,
  ..._packetControlledFields,
  'uuid',
  'flow',
  'encryption',
};

const _trojanControlledFields = {..._transportControlledFields, 'password'};

const _anyTlsControlledFields = {
  'password',
  'sni',
  'alpn',
  'client-fingerprint',
  'fingerprint',
  'certificate',
  'private-key',
  'skip-cert-verify',
  'ech-opts',
  'idle-session-check-interval',
  'idle-session-timeout',
  'min-idle-session',
};

const _hysteria2ControlledFields = {
  'password',
  'sni',
  'obfs',
  'obfs-password',
  'alpn',
  'fingerprint',
  'up',
  'down',
  'skip-cert-verify',
};

const _easytierControlledFields = {
  'network-name',
  'network-secret',
  'hostname',
  'ipv4',
  'dhcp',
  'peers',
  'listeners',
  'no-listener',
  'mapped-listeners',
  'exit-nodes',
  'proxy-networks',
  'instance-name',
  'state-dir',
  'accept-dns',
  'enable-exit-node',
  'enable-encryption',
  'encryption-algorithm',
  'private-mode',
  'latency-first',
  'disable-p2p',
  'enable-kcp-proxy',
  'disable-kcp-input',
  'enable-quic-proxy',
  'disable-quic-input',
  'mtu',
  'tld-dns-zone',
  'secure-mode',
  'local-private-key',
  'local-public-key',
  'dialer-proxy',
  'interface-name',
  'routing-mark',
  'ip-version',
};

const _easytierEncryptionAlgorithms = [
  '',
  'aes-gcm',
  'aes-256-gcm',
  'chacha20',
  'xor',
];

const _easytierIpVersions = [
  '',
  'dual',
  'ipv4',
  'ipv6',
  'ipv4-prefer',
  'ipv6-prefer',
];

const _controlledFieldsByType = <String, Set<String>>{
  'ss': _ssControlledFields,
  'socks5': _socks5ControlledFields,
  'ssh': _sshControlledFields,
  'vless': _vlessControlledFields,
  'trojan': _trojanControlledFields,
  'anytls': _anyTlsControlledFields,
  'nowhere': _nowhereControlledFields,
  'sudoku': _sudokuControlledFields,
  'hysteria2': _hysteria2ControlledFields,
  'easytier': _easytierControlledFields,
};

class LocalProxyEditPage extends StatefulWidget {
  final LocalProxy? proxy;
  final String? initialType;

  const LocalProxyEditPage({super.key, this.proxy, this.initialType});

  @override
  State<LocalProxyEditPage> createState() => _LocalProxyEditPageState();
}

class _LocalProxyEditPageState extends State<LocalProxyEditPage> {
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
  late final TextEditingController _poolController;
  late final TextEditingController _pinController;
  late final TextEditingController _maxConcurrentDialsController;
  late final TextEditingController _warmBackoffInitialController;
  late final TextEditingController _warmBackoffMaxController;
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
  late bool _prewarmOnStart;
  late bool _muxEnabled;
  late bool _morph;
  late bool _supportX25519Mlkem768;
  late bool _v2rayHttpUpgrade;
  late bool _v2rayHttpUpgradeFastOpen;
  late bool _xhttpAdvancedExpanded;
  late String _up;
  late String _down;
  late String _nowhereVersion;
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

  bool get _isNowhere3 => _nowhereVersion == 'nw3';

  bool get _dedicatedTcpTcp => _up == 'tcp' && _down == 'tcp' && !_muxEnabled;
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
    _poolController = TextEditingController(
      text: config['pool']?.toString() ?? '',
    );
    _pinController = TextEditingController(
      text: config['pin']?.toString() ?? '',
    );
    _maxConcurrentDialsController = TextEditingController(
      text: config['max-concurrent-dials']?.toString() ?? '',
    );
    _warmBackoffInitialController = TextEditingController(
      text: config['warm-backoff-initial']?.toString() ?? '',
    );
    _warmBackoffMaxController = TextEditingController(
      text: config['warm-backoff-max']?.toString() ?? '',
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

    _udpWasSpecified = config.containsKey('udp');
    _udp = _udpWasSpecified
        ? config['udp'] == true
        : _type != 'socks5' && _type != 'easytier';
    _skipCertVerify = config['skip-cert-verify'] == true;
    _prewarmOnStart = config['prewarm-on-start'] == true;
    _nowhereVersion = _nowhereVersionFromConfig(config);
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
    final legacyCarrier = (config['network'] ?? config['net'])?.toString();
    _up = config['up']?.toString() ?? legacyCarrier ?? 'udp';
    _down = config['down']?.toString() ?? legacyCarrier ?? 'udp';
    if (!const {'tcp', 'udp'}.contains(_up)) {
      _up = 'udp';
    }
    if (!const {'tcp', 'udp'}.contains(_down)) {
      _down = 'udp';
    }
    final muxValue = config['mux'];
    _muxEnabled = muxValue == 1 || muxValue == '1';
    if (_up == 'udp' && _down == 'udp') {
      _muxEnabled = false;
    }
    // Morph is off by default on Nowhere 2 and on by default on Nowhere 3;
    // an explicit value in the config always wins.
    _morph = config.containsKey('morph')
        ? _isNowhereEnabledFlag(config['morph'])
        : _isNowhere3;
    _network = config['network']?.toString() ?? 'tcp';
    if (!_networks.contains(_network)) {
      _network = 'tcp';
    }
    if (realityOpts.isNotEmpty ||
        (config['reality-opts'] is Map &&
            (config['reality-opts'] as Map).isNotEmpty)) {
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
    _poolController.dispose();
    _pinController.dispose();
    _maxConcurrentDialsController.dispose();
    _warmBackoffInitialController.dispose();
    _warmBackoffMaxController.dispose();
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

  bool _isNowhereEnabledFlag(dynamic value) {
    return value == true ||
        value == 1 ||
        value == '1' ||
        value?.toString().toLowerCase() == 'true';
  }

  bool _isValidNonNegativeInteger(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return true;
    final value = int.tryParse(text);
    return value != null && value >= 0;
  }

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

  bool _fitsNowhereField(String value) {
    try {
      return utf8.encode(value).length <= 255;
    } catch (_) {
      return false;
    }
  }

  bool get _isTransportProtocol => _type == 'vless' || _type == 'trojan';

  Set<String> _controlledFieldsForType(String type) {
    return _controlledFieldsByType[type] ?? const <String>{};
  }

  Map<String, dynamic> _buildConfig() {
    final base = widget.proxy == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(widget.proxy!.config);
    final fieldsToClear = <String>{
      ..._commonControlledFields,
      ..._controlledFieldsForType(_type),
    };
    final previousType = widget.proxy?.type;
    if (previousType != null && previousType != _type) {
      fieldsToClear.addAll(_controlledFieldsForType(previousType));
    }
    for (final field in fieldsToClear) {
      base.remove(field);
    }
    base.addAll({'name': _nameController.text.trim(), 'type': _type});
    if (_type != 'easytier') {
      base['server'] = _serverController.text.trim();
      base['port'] = _port;
    }
    final preserveMissingUdp =
        widget.proxy != null &&
        !_udpWasSpecified &&
        !_udpTouched &&
        previousType == _type;
    if (_type == 'easytier') {
      if (_udp) {
        base['udp'] = true;
      }
    } else if (_type != 'ssh' && !preserveMissingUdp) {
      base['udp'] = _udp;
    }
    switch (_type) {
      case 'ss':
        base['cipher'] = _cipherController.text.trim();
        base['password'] = _passwordController.text;
      case 'socks5':
        if (_usernameController.text.trim().isNotEmpty) {
          base['username'] = _usernameController.text.trim();
        }
        if (_passwordController.text.isNotEmpty) {
          base['password'] = _passwordController.text;
        }
        base['tls'] = _tls;
        if (_tls) {
          base['skip-cert-verify'] = _skipCertVerify;
          if (_fingerprintController.text.trim().isNotEmpty) {
            base['fingerprint'] = _fingerprintController.text.trim();
          }
          if (_certificateController.text.trim().isNotEmpty) {
            base['certificate'] = _certificateController.text.trim();
          }
          if (_privateKeyController.text.trim().isNotEmpty) {
            base['private-key'] = _privateKeyController.text.trim();
          }
        }
      case 'ssh':
        base['username'] = _usernameController.text.trim();
        if (_passwordController.text.isNotEmpty) {
          base['password'] = _passwordController.text;
        }
        if (_privateKeyController.text.trim().isNotEmpty) {
          base['private-key'] = _privateKeyController.text.trim();
        }
        if (_privateKeyPassphraseController.text.isNotEmpty) {
          base['private-key-passphrase'] = _privateKeyPassphraseController.text;
        }
        final hostKeys = _splitLines(
          _hostKeyController.text,
          preserveSpaces: true,
        );
        if (hostKeys.isNotEmpty) {
          base['host-key'] = hostKeys;
        }
        final hostKeyAlgorithms = _splitCsv(_hostKeyAlgorithmsController.text);
        if (hostKeyAlgorithms.isNotEmpty) {
          base['host-key-algorithms'] = hostKeyAlgorithms;
        }
      case 'vless':
        base['uuid'] = _uuidController.text.trim();
        if (_flow.isNotEmpty) {
          base['flow'] = _flow;
        }
        if (_encryptionController.text.trim().isNotEmpty) {
          base['encryption'] = _encryptionController.text.trim();
        }
        _applyTransportAndTls(base, servernameKey: 'servername');
        _applyPacketEncoding(base);
      case 'trojan':
        base['password'] = _passwordController.text;
        _applyTransportAndTls(base, servernameKey: 'sni');
      case 'anytls':
        base['password'] = _passwordController.text;
        _applySni(base);
        _applyAlpn(base);
        _applyTlsOptions(base);
        _applyEch(base);
        final idleSessionCheckInterval = _intOrNull(
          _idleSessionCheckIntervalController.text,
        );
        if (idleSessionCheckInterval != null) {
          base['idle-session-check-interval'] = idleSessionCheckInterval;
        }
        final idleSessionTimeout = _intOrNull(
          _idleSessionTimeoutController.text,
        );
        if (idleSessionTimeout != null) {
          base['idle-session-timeout'] = idleSessionTimeout;
        }
        final minIdleSession = _intOrNull(_minIdleSessionController.text);
        if (minIdleSession != null) {
          base['min-idle-session'] = minIdleSession;
        }
      case 'nowhere':
        base['password'] = _keyController.text;
        base['alpn'] = [_nowhereVersion];
        _applySni(base);
        base['skip-cert-verify'] = _skipCertVerify;
        if (_pinController.text.trim().isNotEmpty) {
          base['pin'] = _pinController.text.trim();
        }
        if (_isNowhere3) {
          base['net'] = _nowhereNet;
          base['morph'] = _morph;
          base['grade'] = _nowhereGrade;
          base['cipher'] = _nowhereCipher;
          base['udp-mode'] = _nowhereUDPMode;
          _applyNowhereDialerAndCongestion(base);
        } else {
          _applyNowhereTlsOptions(base);
          _applyEch(base);
          base['up'] = _up;
          base['down'] = _down;
          if (_muxEnabled) {
            base['mux'] = 1;
          }
          base['morph'] = _morph;
          if (_dedicatedTcpTcp) {
            final pool = _intOrNull(_poolController.text);
            if (pool != null) {
              base['pool'] = pool;
            }
          }
          base['prewarm-on-start'] = _prewarmOnStart;
          final maxConcurrentDials = _intOrNull(
            _maxConcurrentDialsController.text,
          );
          if (maxConcurrentDials != null) {
            base['max-concurrent-dials'] = maxConcurrentDials;
          }
          final warmBackoffInitial = _intOrNull(
            _warmBackoffInitialController.text,
          );
          if (warmBackoffInitial != null) {
            base['warm-backoff-initial'] = warmBackoffInitial;
          }
          final warmBackoffMax = _intOrNull(_warmBackoffMaxController.text);
          if (warmBackoffMax != null) {
            base['warm-backoff-max'] = warmBackoffMax;
          }
          _applyNowhereDialerAndCongestion(base);
        }
      case 'sudoku':
        base['key'] = _keyController.text;
        base['aead-method'] = _sudokuAeadMethod;
        base['table-type'] = _sudokuTableType;
        base['multiplex'] = _sudokuMultiplex;
        final paddingMin = _intOrNull(_paddingMinController.text);
        if (paddingMin != null) {
          base['padding-min'] = paddingMin;
        }
        final paddingMax = _intOrNull(_paddingMaxController.text);
        if (paddingMax != null) {
          base['padding-max'] = paddingMax;
        }
        if (_customTableController.text.trim().isNotEmpty) {
          base['custom-table'] = _customTableController.text.trim();
        }
        final customTables = _splitLines(_customTablesController.text);
        if (customTables.isNotEmpty) {
          base['custom-tables'] = customTables;
        }
        if (_enablePureDownlink) {
          base['enable-pure-downlink'] = true;
        }
        if (_httpMask) {
          base['http-mask'] = true;
          base['http-mask-mode'] = _httpMaskMode;
          if (_httpMaskTls) {
            base['http-mask-tls'] = true;
          }
          if (_httpMaskHostController.text.trim().isNotEmpty) {
            base['http-mask-host'] = _httpMaskHostController.text.trim();
          }
          if (_pathRootController.text.trim().isNotEmpty) {
            base['path-root'] = _pathRootController.text.trim();
          }
        }
      case 'hysteria2':
        base['password'] = _passwordController.text;
        if (_sniController.text.trim().isNotEmpty) {
          base['sni'] = _sniController.text.trim();
        }
        if (_obfsController.text.trim().isNotEmpty) {
          base['obfs'] = _obfsController.text.trim();
        }
        if (_obfsPasswordController.text.isNotEmpty) {
          base['obfs-password'] = _obfsPasswordController.text;
        }
        _applyAlpn(base);
        if (_fingerprintController.text.trim().isNotEmpty) {
          base['fingerprint'] = _fingerprintController.text.trim();
        }
        if (_hysteria2UpController.text.trim().isNotEmpty) {
          base['up'] = _hysteria2UpController.text.trim();
        }
        if (_hysteria2DownController.text.trim().isNotEmpty) {
          base['down'] = _hysteria2DownController.text.trim();
        }
        base['skip-cert-verify'] = _skipCertVerify;
      case 'easytier':
        _applyEasyTier(base);
    }
    return base;
  }

  void _applyEasyTier(Map<String, dynamic> base) {
    void putString(String key, TextEditingController controller) {
      final value = controller.text.trim();
      if (value.isNotEmpty) {
        base[key] = value;
      }
    }

    void putLines(String key, TextEditingController controller) {
      final values = _splitLines(controller.text);
      if (values.isNotEmpty) {
        base[key] = values;
      }
    }

    putString('network-name', _networkNameController);
    putString('network-secret', _networkSecretController);
    putString('hostname', _hostnameController);
    putString('ipv4', _overlayIpv4Controller);
    if (_dhcp) {
      base['dhcp'] = true;
    }
    putLines('peers', _peersController);
    putLines('listeners', _listenersController);
    if (!_noListener) {
      base['no-listener'] = false;
    }
    putLines('mapped-listeners', _mappedListenersController);
    putLines('exit-nodes', _exitNodesController);
    putLines('proxy-networks', _proxyNetworksController);
    putString('instance-name', _instanceNameController);
    putString('state-dir', _stateDirController);
    if (_acceptDns) {
      base['accept-dns'] = true;
    }
    if (_enableExitNode) {
      base['enable-exit-node'] = true;
    }
    if (!_enableEncryption) {
      base['enable-encryption'] = false;
    }
    putString('encryption-algorithm', _encryptionAlgorithmController);
    if (_privateMode) {
      base['private-mode'] = true;
    }
    if (_latencyFirst) {
      base['latency-first'] = true;
    }
    if (_disableP2p) {
      base['disable-p2p'] = true;
    }
    if (_enableKcpProxy) {
      base['enable-kcp-proxy'] = true;
    }
    if (_disableKcpInput) {
      base['disable-kcp-input'] = true;
    }
    if (_enableQuicProxy) {
      base['enable-quic-proxy'] = true;
    }
    if (_disableQuicInput) {
      base['disable-quic-input'] = true;
    }
    final mtu = _intOrNull(_mtuController.text);
    if (mtu != null) {
      base['mtu'] = mtu;
    }
    putString('tld-dns-zone', _tldDnsZoneController);
    if (_secureMode) {
      base['secure-mode'] = true;
    }
    putString('local-private-key', _localPrivateKeyController);
    putString('local-public-key', _localPublicKeyController);
    putString('dialer-proxy', _dialerProxyController);
    putString('interface-name', _interfaceNameController);
    final routingMark = _intOrNull(_routingMarkController.text);
    if (routingMark != null) {
      base['routing-mark'] = routingMark;
    }
    if (_ipVersion.isNotEmpty) {
      base['ip-version'] = _ipVersion;
    }
  }

  void _applyTransportAndTls(
    Map<String, dynamic> base, {
    required String servernameKey,
  }) {
    base['network'] = _network;
    final sni = _sniController.text.trim().isNotEmpty
        ? _sniController.text.trim()
        : _serverController.text.trim();
    base[servernameKey] = sni;

    final useTls = _security == 'tls' || _security == 'reality';
    base['tls'] = useTls;
    base['skip-cert-verify'] = _skipCertVerify;
    _applyAlpn(base);
    if (_clientFingerprintController.text.trim().isNotEmpty) {
      base['client-fingerprint'] = _clientFingerprintController.text.trim();
    }
    if (_fingerprintController.text.trim().isNotEmpty) {
      base['fingerprint'] = _fingerprintController.text.trim();
    }

    if (_security == 'reality') {
      final realityOpts = <String, dynamic>{};
      if (_realityPublicKeyController.text.trim().isNotEmpty) {
        realityOpts['public-key'] = _realityPublicKeyController.text.trim();
      }
      if (_realityShortIdController.text.trim().isNotEmpty) {
        realityOpts['short-id'] = _realityShortIdController.text.trim();
      }
      if (_supportX25519Mlkem768) {
        realityOpts['support-x25519mlkem768'] = true;
      }
      if (realityOpts.isNotEmpty) {
        base['reality-opts'] = realityOpts;
      }
    }

    switch (_network) {
      case 'ws':
      case 'httpupgrade':
        final wsOpts = <String, dynamic>{
          'path': _wsPathController.text.trim().isNotEmpty
              ? _wsPathController.text.trim()
              : '/',
        };
        if (_wsHostController.text.trim().isNotEmpty) {
          wsOpts['headers'] = {'Host': _wsHostController.text.trim()};
        }
        final maxEarly = _intOrNull(_maxEarlyDataController.text);
        if (maxEarly != null) {
          wsOpts['max-early-data'] = maxEarly;
        }
        if (_earlyDataHeaderNameController.text.trim().isNotEmpty) {
          wsOpts['early-data-header-name'] = _earlyDataHeaderNameController.text
              .trim();
        }
        if (_network == 'httpupgrade' || _v2rayHttpUpgrade) {
          wsOpts['v2ray-http-upgrade'] = true;
        }
        if (_v2rayHttpUpgradeFastOpen) {
          wsOpts['v2ray-http-upgrade-fast-open'] = true;
        }
        base['ws-opts'] = wsOpts;
      case 'grpc':
        final grpcOpts = <String, dynamic>{};
        if (_grpcServiceNameController.text.trim().isNotEmpty) {
          grpcOpts['grpc-service-name'] = _grpcServiceNameController.text
              .trim();
        }
        if (_grpcUserAgentController.text.trim().isNotEmpty) {
          grpcOpts['grpc-user-agent'] = _grpcUserAgentController.text.trim();
        }
        if (grpcOpts.isNotEmpty) {
          base['grpc-opts'] = grpcOpts;
        }
      case 'http':
        final httpOpts = <String, dynamic>{
          'method': _httpMethod,
          'path': _httpPathController.text.trim().isNotEmpty
              ? [_httpPathController.text.trim()]
              : ['/'],
        };
        if (_httpHostController.text.trim().isNotEmpty) {
          httpOpts['headers'] = {
            'Host': [_httpHostController.text.trim()],
          };
        }
        base['http-opts'] = httpOpts;
      case 'h2':
        final h2Opts = <String, dynamic>{
          'path': _h2PathController.text.trim().isNotEmpty
              ? _h2PathController.text.trim()
              : '/',
        };
        final hosts = _splitCsv(_h2HostController.text);
        if (hosts.isNotEmpty) {
          h2Opts['host'] = hosts;
        }
        base['h2-opts'] = h2Opts;
      case 'xhttp':
        final xhttpOpts = <String, dynamic>{};
        if (_xhttpPathController.text.trim().isNotEmpty) {
          xhttpOpts['path'] = _xhttpPathController.text.trim();
        }
        if (_xhttpHostController.text.trim().isNotEmpty) {
          xhttpOpts['host'] = _xhttpHostController.text.trim();
        }
        if (_xhttpMode.isNotEmpty) {
          xhttpOpts['mode'] = _xhttpMode;
        }
        final headers = _parseHeaders(_xhttpHeadersController.text);
        if (headers.isNotEmpty) {
          xhttpOpts['headers'] = headers;
        }
        if (xhttpOpts.isNotEmpty) {
          base['xhttp-opts'] = xhttpOpts;
        }
    }
  }

  void _applyPacketEncoding(Map<String, dynamic> base) {
    if (_packetEncoding.isEmpty) return;
    base['packet-encoding'] = _packetEncoding;
    if (_packetEncoding == 'xudp') {
      base['xudp'] = true;
    } else if (_packetEncoding == 'packet') {
      base['packet-addr'] = true;
    }
  }

  void _applySni(Map<String, dynamic> base) {
    if (_sniController.text.trim().isNotEmpty) {
      base['sni'] = _sniController.text.trim();
    }
  }

  void _applyAlpn(Map<String, dynamic> base) {
    final alpn = _splitCsv(_alpnController.text);
    if (alpn.isNotEmpty) {
      base['alpn'] = alpn;
    } else if (_alpnController.text.trim().isNotEmpty) {
      base['alpn'] = _alpnController.text.trim();
    }
  }

  static final _nowhereServiceKeyPattern = RegExp(r'^[0-9a-f]{32}$');

  /// Nowhere 3 requires the shared key to be exactly 32 lowercase hexadecimal
  /// characters; Nowhere 2 accepts 32-64 bytes of raw UTF-8.
  bool _isNowhere3ServiceKey(String value) {
    return _nowhereServiceKeyPattern.hasMatch(value);
  }

  String _nowhereVersionFromConfig(Map<String, dynamic> config) {
    final alpn = config['alpn'];
    final values = alpn is List
        ? alpn
        : alpn is String
        ? [alpn]
        : const [];
    return values.length == 1 && values.first == 'nw2' ? 'nw2' : 'nw3';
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

  void _applyNowhereTlsOptions(Map<String, dynamic> base) {
    if (_clientFingerprintController.text.trim().isNotEmpty) {
      base['client-fingerprint'] = _clientFingerprintController.text.trim();
    }
    if (_fingerprintController.text.trim().isNotEmpty) {
      base['fingerprint'] = _fingerprintController.text.trim();
    }
    if (_certificateController.text.trim().isNotEmpty) {
      base['certificate'] = _certificateController.text.trim();
    }
    if (_privateKeyController.text.trim().isNotEmpty) {
      base['private-key'] = _privateKeyController.text.trim();
    }
  }

  void _applyNowhereDialerAndCongestion(Map<String, dynamic> base) {
    if (_dialerProxyController.text.trim().isNotEmpty) {
      base['dialer-proxy'] = _dialerProxyController.text.trim();
    }
    if (_congestionControllerController.text.trim().isNotEmpty) {
      base['congestion-controller'] = _congestionControllerController.text
          .trim();
    }
    final cwnd = _intOrNull(_cwndController.text);
    if (cwnd != null) {
      base['cwnd'] = cwnd;
    }
  }

  void _applyTlsOptions(Map<String, dynamic> base) {
    if (_clientFingerprintController.text.trim().isNotEmpty) {
      base['client-fingerprint'] = _clientFingerprintController.text.trim();
    }
    if (_fingerprintController.text.trim().isNotEmpty) {
      base['fingerprint'] = _fingerprintController.text.trim();
    }
    if (_certificateController.text.trim().isNotEmpty) {
      base['certificate'] = _certificateController.text.trim();
    }
    if (_privateKeyController.text.trim().isNotEmpty) {
      base['private-key'] = _privateKeyController.text.trim();
    }
    base['skip-cert-verify'] = _skipCertVerify;
  }

  void _applyEch(Map<String, dynamic> base) {
    if (!_echEnabled) return;
    final echOpts = <String, dynamic>{'enable': true};
    if (_echConfigController.text.trim().isNotEmpty) {
      echOpts['config'] = _echConfigController.text.trim();
    }
    if (_echQueryServerNameController.text.trim().isNotEmpty) {
      echOpts['query-server-name'] = _echQueryServerNameController.text.trim();
    }
    base['ech-opts'] = echOpts;
  }

  String? _validateCommon() {
    final appLocalizations = context.appLocalizations;
    if (_nameController.text.trim().isEmpty) {
      return appLocalizations.localProxyNameEmpty;
    }
    if (_type != 'easytier') {
      if (_serverController.text.trim().isEmpty) {
        return appLocalizations.localProxyServerEmpty;
      }
      if (_port == null) {
        return appLocalizations.localProxyPortInvalid;
      }
    }
    switch (_type) {
      case 'ss':
        if (_cipherController.text.trim().isEmpty ||
            _passwordController.text.isEmpty) {
          return appLocalizations.localProxySsAuthEmpty;
        }
      case 'socks5':
        if (_passwordController.text.isNotEmpty &&
            _usernameController.text.trim().isEmpty) {
          return appLocalizations.localProxyUsernameEmpty;
        }
        if (_tls) {
          final hasCertificate = _certificateController.text.trim().isNotEmpty;
          final hasPrivateKey = _privateKeyController.text.trim().isNotEmpty;
          if (hasCertificate != hasPrivateKey) {
            return appLocalizations.localProxyTlsKeyPairRequired;
          }
        }
      case 'ssh':
        if (_usernameController.text.trim().isEmpty) {
          return appLocalizations.localProxyUsernameEmpty;
        }
        final hasPrivateKey = _privateKeyController.text.trim().isNotEmpty;
        if (_privateKeyPassphraseController.text.isNotEmpty && !hasPrivateKey) {
          return appLocalizations.localProxySshPassphraseWithoutKey;
        }
        if (_passwordController.text.isEmpty && !hasPrivateKey) {
          return appLocalizations.localProxySshAuthEmpty;
        }
      case 'vless':
        if (_uuidController.text.trim().isEmpty) {
          return appLocalizations.localProxyUuidEmpty;
        }
      case 'trojan':
        if (_passwordController.text.isEmpty) {
          return appLocalizations.localProxyPasswordEmpty;
        }
      case 'anytls':
        if (_passwordController.text.isEmpty) {
          return appLocalizations.localProxyAnyTlsPasswordEmpty;
        }
      case 'nowhere':
        final sharedKey = _keyController.text;
        if (sharedKey.isEmpty) {
          return appLocalizations.localProxyNowhereKeyEmpty;
        }
        if (_isNowhere3) {
          if (!_isNowhere3ServiceKey(sharedKey)) {
            return appLocalizations.localProxyNowhereKeyInvalidNw3;
          }
          if (!_isValidNonNegativeInteger(_cwndController)) {
            return appLocalizations.localProxyNowhereAdvancedInvalid;
          }
        } else {
          if (!_fitsNowhereField(sharedKey)) {
            return appLocalizations.localProxyNowhereInputTooLong;
          }
          if (!['tcp', 'udp'].contains(_up) ||
              !['tcp', 'udp'].contains(_down)) {
            return appLocalizations.localProxyCarrierInvalid;
          }
          if (_dedicatedTcpTcp) {
            final pool = _intOrNull(_poolController.text);
            if (_poolController.text.trim().isNotEmpty &&
                (pool == null || pool < 0 || pool > 256)) {
              return appLocalizations.localProxyPoolInvalid;
            }
          }
          if (!_isValidNonNegativeInteger(_maxConcurrentDialsController) ||
              !_isValidNonNegativeInteger(_warmBackoffInitialController) ||
              !_isValidNonNegativeInteger(_warmBackoffMaxController) ||
              !_isValidNonNegativeInteger(_cwndController)) {
            return appLocalizations.localProxyNowhereAdvancedInvalid;
          }
          final warmBackoffInitial = _intOrNull(
            _warmBackoffInitialController.text,
          );
          final warmBackoffMax = _intOrNull(_warmBackoffMaxController.text);
          final effectiveWarmBackoffInitial =
              warmBackoffInitial == null || warmBackoffInitial == 0
              ? 1
              : warmBackoffInitial;
          final effectiveWarmBackoffMax =
              warmBackoffMax == null || warmBackoffMax == 0
              ? 30
              : warmBackoffMax;
          if (effectiveWarmBackoffInitial > effectiveWarmBackoffMax) {
            return appLocalizations.localProxyNowhereAdvancedInvalid;
          }
        }
      case 'sudoku':
        if (_keyController.text.isEmpty) {
          return appLocalizations.localProxySudokuKeyEmpty;
        }
      case 'hysteria2':
        if (_passwordController.text.isEmpty) {
          return appLocalizations.localProxyPasswordEmpty;
        }
      case 'easytier':
        if (_networkNameController.text.trim().isEmpty) {
          return appLocalizations.localProxyNetworkNameEmpty;
        }
        final peers = _splitLines(_peersController.text);
        final listeners = _splitLines(_listenersController.text);
        if (listeners.isEmpty && _noListener && peers.isEmpty) {
          return appLocalizations.localProxyPeersRequired;
        }
        final hasPrivateKey = _localPrivateKeyController.text.trim().isNotEmpty;
        final hasPublicKey = _localPublicKeyController.text.trim().isNotEmpty;
        if (hasPrivateKey != hasPublicKey) {
          return appLocalizations.localProxyEasyTierKeyPairRequired;
        }
        final ipv4 = _overlayIpv4Controller.text.trim();
        if (ipv4.isNotEmpty && !_isValidIpv4Cidr(ipv4)) {
          return appLocalizations.localProxyIpv4CidrInvalid;
        }
        if (!_isValidOptionalInteger(_mtuController) ||
            !_isValidOptionalInteger(_routingMarkController)) {
          return appLocalizations.localProxyEasyTierAdvancedInvalid;
        }
    }
    return null;
  }

  Future<void> _handleSave() async {
    final error = _validateCommon();
    if (error != null) {
      dialogs.showBanner(error);
      return;
    }
    final name = _nameController.text.trim();
    final finalName = widget.proxy == null
        ? localProxyStore.uniqueName(name.isEmpty ? 'Local Proxy' : name)
        : name;
    final config = _buildConfig();
    config['name'] = finalName;
    final now = DateTime.now();
    final proxy = LocalProxy(
      id: widget.proxy?.id ?? snowflake.id,
      name: finalName,
      type: _type,
      enabled: widget.proxy?.enabled ?? true,
      config: config,
      tags: widget.proxy?.tags ?? const [],
      sortIndex: widget.proxy?.sortIndex,
      createdAt: widget.proxy?.createdAt ?? now,
      updatedAt: now,
    );
    if (widget.proxy == null) {
      await localProxyStore.add(proxy);
    } else {
      await localProxyStore.update(proxy);
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  String _protocolLabel() {
    final l10n = context.appLocalizations;
    return switch (_type) {
      'ss' => l10n.ss,
      'socks5' => l10n.socks5,
      'ssh' => l10n.ssh,
      'vless' => l10n.vless,
      'trojan' => l10n.trojan,
      'anytls' => l10n.anytls,
      'nowhere' => _isNowhere3 ? '${l10n.nowhere} 3' : '${l10n.nowhere} 2',
      'sudoku' => l10n.sudoku,
      'hysteria2' => l10n.hysteria2,
      'easytier' => l10n.easytier,
      _ => _type.toUpperCase(),
    };
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int? maxLines,
    int? minLines,
    String? hintText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: ValueKey('field:$label'),
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines ?? 1,
          minLines: minLines,
          decoration: InputDecoration(hintText: hintText ?? label),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<({String value, String label})> items,
    required ValueChanged<String?> onChanged,
  }) {
    final effective = items.any((e) => e.value == value)
        ? value
        : items.first.value;
    final labelMap = {for (final item in items) item.value: item.label};
    return Card(
      child: ListItem<String>.options(
        title: Text(label),
        options: [for (final item in items) item.value],
        value: effective,
        textBuilder: (v) => labelMap[v] ?? v,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildCommonFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
        _buildTextField(_nameController, appLocalizations.name),
        if (_type != 'easytier') ...[
          const SizedBox(height: 16),
          _buildTextField(_serverController, appLocalizations.server),
          const SizedBox(height: 16),
          _buildTextField(
            _portController,
            appLocalizations.port,
            keyboardType: TextInputType.number,
          ),
        ],
      ],
    );
  }

  Widget _buildSwitch({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListItem.toggle(
      title: Text(title),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _buildEasyTierIdentityFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          appLocalizations.protocolAuth,
          style: AppTextStyle.subheadline.of(context, emphasized: true),
        ),
        const SizedBox(height: 12),
        _buildTextField(_networkNameController, appLocalizations.networkName),
        const SizedBox(height: 16),
        _buildTextField(
          _networkSecretController,
          appLocalizations.networkSecret,
        ),
        const SizedBox(height: 16),
        _buildTextField(_hostnameController, appLocalizations.hostname),
        const SizedBox(height: 16),
        _buildTextField(_overlayIpv4Controller, appLocalizations.overlayIpv4),
        _buildSwitch(
          title: appLocalizations.dhcp,
          value: _dhcp,
          onChanged: (value) => setState(() => _dhcp = value),
        ),
        const SizedBox(height: 8),
        _buildTextField(
          _peersController,
          appLocalizations.peers,
          minLines: 3,
          maxLines: 8,
        ),
      ],
    );
  }

  Widget _buildEasyTierAdvancedFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
        _buildSwitch(
          title: appLocalizations.noListener,
          value: _noListener,
          onChanged: (value) => setState(() => _noListener = value),
        ),
        const SizedBox(height: 8),
        _buildTextField(
          _listenersController,
          appLocalizations.listeners,
          minLines: 2,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _mappedListenersController,
          appLocalizations.mappedListeners,
          minLines: 2,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _exitNodesController,
          appLocalizations.exitNodes,
          minLines: 2,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _proxyNetworksController,
          appLocalizations.proxyNetworks,
          minLines: 2,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        _buildTextField(_instanceNameController, appLocalizations.instanceName),
        const SizedBox(height: 16),
        _buildTextField(_stateDirController, appLocalizations.stateDir),
        const SizedBox(height: 16),
        _buildTextField(
          _localPrivateKeyController,
          appLocalizations.localPrivateKey,
          minLines: 2,
          maxLines: 4,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _localPublicKeyController,
          appLocalizations.localPublicKey,
          minLines: 2,
          maxLines: 4,
        ),
        _buildSwitch(
          title: appLocalizations.secureMode,
          value: _secureMode,
          onChanged: (value) => setState(() => _secureMode = value),
        ),
        _buildSwitch(
          title: appLocalizations.acceptDns,
          value: _acceptDns,
          onChanged: (value) => setState(() => _acceptDns = value),
        ),
        _buildSwitch(
          title: appLocalizations.enableExitNode,
          value: _enableExitNode,
          onChanged: (value) => setState(() => _enableExitNode = value),
        ),
        _buildSwitch(
          title: appLocalizations.enableEncryption,
          value: _enableEncryption,
          onChanged: (value) => setState(() => _enableEncryption = value),
        ),
        const SizedBox(height: 8),
        _buildDropdown(
          label: appLocalizations.encryptionAlgorithm,
          value: _encryptionAlgorithmController.text,
          items: [
            for (final algorithm in _easytierEncryptionAlgorithms)
              (
                value: algorithm,
                label: algorithm.isEmpty
                    ? appLocalizations.noneOption
                    : algorithm,
              ),
            if (!_easytierEncryptionAlgorithms.contains(
                  _encryptionAlgorithmController.text,
                ) &&
                _encryptionAlgorithmController.text.isNotEmpty)
              (
                value: _encryptionAlgorithmController.text,
                label: _encryptionAlgorithmController.text,
              ),
          ],
          onChanged: (value) {
            setState(() => _encryptionAlgorithmController.text = value ?? '');
          },
        ),
        _buildSwitch(
          title: appLocalizations.privateMode,
          value: _privateMode,
          onChanged: (value) => setState(() => _privateMode = value),
        ),
        _buildSwitch(
          title: appLocalizations.latencyFirst,
          value: _latencyFirst,
          onChanged: (value) => setState(() => _latencyFirst = value),
        ),
        _buildSwitch(
          title: appLocalizations.disableP2p,
          value: _disableP2p,
          onChanged: (value) => setState(() => _disableP2p = value),
        ),
        _buildSwitch(
          title: appLocalizations.enableKcpProxy,
          value: _enableKcpProxy,
          onChanged: (value) => setState(() => _enableKcpProxy = value),
        ),
        _buildSwitch(
          title: appLocalizations.disableKcpInput,
          value: _disableKcpInput,
          onChanged: (value) => setState(() => _disableKcpInput = value),
        ),
        _buildSwitch(
          title: appLocalizations.enableQuicProxy,
          value: _enableQuicProxy,
          onChanged: (value) => setState(() => _enableQuicProxy = value),
        ),
        _buildSwitch(
          title: appLocalizations.disableQuicInput,
          value: _disableQuicInput,
          onChanged: (value) => setState(() => _disableQuicInput = value),
        ),
        const SizedBox(height: 8),
        _buildTextField(
          _mtuController,
          appLocalizations.mtu,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        _buildTextField(_tldDnsZoneController, appLocalizations.tldDnsZone),
        const SizedBox(height: 16),
        _buildTextField(_dialerProxyController, appLocalizations.dialerProxy),
        const SizedBox(height: 16),
        _buildTextField(
          _interfaceNameController,
          appLocalizations.interfaceName,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _routingMarkController,
          appLocalizations.routingMark,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        _buildDropdown(
          label: appLocalizations.ipVersion,
          value: _ipVersion,
          items: [
            for (final version in _easytierIpVersions)
              (
                value: version,
                label: version.isEmpty ? appLocalizations.noneOption : version,
              ),
          ],
          onChanged: (value) => setState(() => _ipVersion = value ?? ''),
        ),
      ],
    );
  }

  Widget _buildAuthFields() {
    final appLocalizations = context.appLocalizations;
    return switch (_type) {
      'ss' => Column(
        children: [
          _buildDropdown(
            label: appLocalizations.cipher,
            value: _cipherController.text,
            items: [
              for (final cipher in _ssCiphers) (value: cipher, label: cipher),
              if (!_ssCiphers.contains(_cipherController.text) &&
                  _cipherController.text.isNotEmpty)
                (value: _cipherController.text, label: _cipherController.text),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _cipherController.text = value);
            },
          ),
          const SizedBox(height: 16),
          _buildTextField(_passwordController, appLocalizations.password),
        ],
      ),
      'socks5' => Column(
        children: [
          _buildTextField(_usernameController, appLocalizations.username),
          const SizedBox(height: 16),
          _buildTextField(_passwordController, appLocalizations.password),
        ],
      ),
      'ssh' => Column(
        children: [
          _buildTextField(_usernameController, appLocalizations.username),
          const SizedBox(height: 16),
          _buildTextField(_passwordController, appLocalizations.password),
          const SizedBox(height: 16),
          _buildTextField(
            _privateKeyController,
            appLocalizations.privateKey,
            minLines: 3,
            maxLines: 8,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _privateKeyPassphraseController,
            appLocalizations.privateKeyPassphrase,
          ),
        ],
      ),
      'vless' => Column(
        children: [
          _buildTextField(_uuidController, appLocalizations.uuid),
          const SizedBox(height: 16),
          _buildDropdown(
            label: appLocalizations.flow,
            value: _flow,
            items: [
              (value: '', label: appLocalizations.noneOption),
              (value: 'xtls-rprx-vision', label: 'xtls-rprx-vision'),
            ],
            onChanged: (value) => setState(() => _flow = value ?? ''),
          ),
          const SizedBox(height: 16),
          _buildTextField(_encryptionController, appLocalizations.encryption),
        ],
      ),
      'trojan' || 'anytls' || 'hysteria2' => _buildTextField(
        _passwordController,
        appLocalizations.password,
      ),
      'nowhere' => _buildTextField(
        _keyController,
        appLocalizations.nowhereShareKey,
      ),
      'sudoku' => _buildTextField(_keyController, appLocalizations.sudokuKey),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _buildSudokuFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
        _buildDropdown(
          label: appLocalizations.encryptionAlgorithm,
          value: _sudokuAeadMethod,
          items: [
            for (final method in _sudokuAeadMethods)
              (value: method, label: method),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _sudokuAeadMethod = value);
          },
        ),
        const SizedBox(height: 16),
        _buildDropdown(
          label: appLocalizations.tableType,
          value: _sudokuTableType,
          items: [
            for (final tableType in _sudokuTableTypes)
              (value: tableType, label: tableType),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _sudokuTableType = value);
          },
        ),
        const SizedBox(height: 16),
        _buildTextField(_customTableController, appLocalizations.customTable),
        const SizedBox(height: 16),
        _buildTextField(
          _customTablesController,
          appLocalizations.customTables,
          minLines: 2,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                _paddingMinController,
                appLocalizations.paddingMin,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildTextField(
                _paddingMaxController,
                appLocalizations.paddingMax,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        _buildSwitch(
          title: appLocalizations.enablePureDownlink,
          value: _enablePureDownlink,
          onChanged: (value) => setState(() => _enablePureDownlink = value),
        ),
        const SizedBox(height: 16),
        _buildDropdown(
          label: appLocalizations.multiplex,
          value: _sudokuMultiplex,
          items: [
            for (final mode in _sudokuMultiplexModes)
              (value: mode, label: mode),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _sudokuMultiplex = value);
          },
        ),
        _buildSwitch(
          title: appLocalizations.httpMask,
          value: _httpMask,
          onChanged: (value) => setState(() => _httpMask = value),
        ),
        if (_httpMask) ...[
          const SizedBox(height: 8),
          _buildDropdown(
            label: appLocalizations.httpMaskMode,
            value: _httpMaskMode,
            items: [
              for (final mode in _sudokuHttpMaskModes)
                (value: mode, label: mode),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _httpMaskMode = value);
            },
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _httpMaskHostController,
            appLocalizations.httpMaskHost,
          ),
          const SizedBox(height: 16),
          _buildTextField(_pathRootController, appLocalizations.pathRoot),
          _buildSwitch(
            title: appLocalizations.tls,
            value: _httpMaskTls,
            onChanged: (value) => setState(() => _httpMaskTls = value),
          ),
        ],
      ],
    );
  }

  Widget _buildTransportFields() {
    final appLocalizations = context.appLocalizations;
    if (_type == 'socks5') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListItem.toggle(
            title: Text(appLocalizations.tls),
            value: _tls,
            onChanged: (value) => setState(() => _tls = value),
          ),
          if (_tls) ...[
            ListItem.toggle(
              title: Text(appLocalizations.skipCertVerify),
              value: _skipCertVerify,
              onChanged: (value) => setState(() => _skipCertVerify = value),
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _fingerprintController,
              appLocalizations.fingerprint,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _certificateController,
              appLocalizations.certificate,
              minLines: 3,
              maxLines: 6,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _privateKeyController,
              appLocalizations.privateKey,
              minLines: 3,
              maxLines: 8,
            ),
          ],
        ],
      );
    }
    if (_type == 'ssh') {
      return Column(
        children: [
          _buildTextField(
            _hostKeyController,
            appLocalizations.hostKey,
            minLines: 3,
            maxLines: 8,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _hostKeyAlgorithmsController,
            appLocalizations.hostKeyAlgorithms,
            minLines: 2,
            maxLines: 6,
          ),
        ],
      );
    }
    if (_isTransportProtocol) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDropdown(
            label: appLocalizations.network,
            value: _network,
            items: [for (final n in _networks) (value: n, label: n)],
            onChanged: (value) => setState(() => _network = value ?? 'tcp'),
          ),
          const SizedBox(height: 16),
          _buildDropdown(
            label: appLocalizations.security,
            value: _security,
            items: [
              (value: 'none', label: appLocalizations.noneOption),
              (value: 'tls', label: appLocalizations.tls),
              (value: 'reality', label: appLocalizations.reality),
            ],
            onChanged: (value) {
              setState(() {
                _security = value ?? 'none';
                _tls = _security != 'none';
              });
            },
          ),
          if (_security != 'none') ...[
            const SizedBox(height: 16),
            _buildTextField(
              _sniController,
              _type == 'vless'
                  ? appLocalizations.servername
                  : appLocalizations.sni,
            ),
            const SizedBox(height: 16),
            _buildTextField(_alpnController, appLocalizations.alpn),
            const SizedBox(height: 16),
            _buildDropdown(
              label: appLocalizations.clientFingerprint,
              value: _clientFingerprintController.text,
              items: [
                for (final fp in _clientFingerprints)
                  (
                    value: fp,
                    label: fp.isEmpty ? appLocalizations.noneOption : fp,
                  ),
                if (!_clientFingerprints.contains(
                      _clientFingerprintController.text,
                    ) &&
                    _clientFingerprintController.text.isNotEmpty)
                  (
                    value: _clientFingerprintController.text,
                    label: _clientFingerprintController.text,
                  ),
              ],
              onChanged: (value) {
                setState(() => _clientFingerprintController.text = value ?? '');
              },
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _fingerprintController,
              appLocalizations.fingerprint,
            ),
            ListItem.toggle(
              title: Text(appLocalizations.skipCertVerify),
              value: _skipCertVerify,
              onChanged: (value) => setState(() => _skipCertVerify = value),
            ),
          ],
          if (_security == 'reality') ...[
            const SizedBox(height: 8),
            Text(
              appLocalizations.reality,
              style: AppTextStyle.subheadline.of(context, emphasized: true),
            ),
            const SizedBox(height: 12),
            _buildTextField(
              _realityPublicKeyController,
              appLocalizations.realityPublicKey,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _realityShortIdController,
              appLocalizations.realityShortId,
            ),
            ListItem.toggle(
              title: Text(appLocalizations.supportX25519Mlkem768),
              value: _supportX25519Mlkem768,
              onChanged: (value) =>
                  setState(() => _supportX25519Mlkem768 = value),
            ),
          ],
          if (_network == 'ws' || _network == 'httpupgrade') ...[
            const SizedBox(height: 8),
            _buildTextField(_wsPathController, appLocalizations.wsPath),
            const SizedBox(height: 16),
            _buildTextField(_wsHostController, appLocalizations.wsHost),
            const SizedBox(height: 16),
            _buildTextField(
              _maxEarlyDataController,
              appLocalizations.maxEarlyData,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _earlyDataHeaderNameController,
              appLocalizations.earlyDataHeaderName,
            ),
            if (_network == 'ws')
              ListItem.toggle(
                title: const Text('v2ray-http-upgrade'),
                value: _v2rayHttpUpgrade,
                onChanged: (value) => setState(() => _v2rayHttpUpgrade = value),
              ),
            ListItem.toggle(
              title: const Text('v2ray-http-upgrade-fast-open'),
              value: _v2rayHttpUpgradeFastOpen,
              onChanged: (value) =>
                  setState(() => _v2rayHttpUpgradeFastOpen = value),
            ),
          ],
          if (_network == 'grpc') ...[
            const SizedBox(height: 8),
            _buildTextField(
              _grpcServiceNameController,
              appLocalizations.grpcServiceName,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _grpcUserAgentController,
              appLocalizations.grpcUserAgent,
            ),
          ],
          if (_network == 'http') ...[
            const SizedBox(height: 8),
            _buildDropdown(
              label: appLocalizations.httpMethod,
              value: _httpMethod,
              items: [for (final m in _httpMethods) (value: m, label: m)],
              onChanged: (value) =>
                  setState(() => _httpMethod = value ?? 'GET'),
            ),
            const SizedBox(height: 16),
            _buildTextField(_httpPathController, appLocalizations.wsPath),
            const SizedBox(height: 16),
            _buildTextField(_httpHostController, appLocalizations.wsHost),
          ],
          if (_network == 'h2') ...[
            const SizedBox(height: 8),
            _buildTextField(_h2PathController, appLocalizations.wsPath),
            const SizedBox(height: 16),
            _buildTextField(_h2HostController, appLocalizations.wsHost),
          ],
          if (_network == 'xhttp') ...[
            const SizedBox(height: 8),
            _buildTextField(_xhttpPathController, appLocalizations.wsPath),
            const SizedBox(height: 16),
            _buildTextField(_xhttpHostController, appLocalizations.wsHost),
            const SizedBox(height: 16),
            _buildDropdown(
              label: appLocalizations.xhttpMode,
              value: _xhttpMode,
              items: [
                for (final m in _xhttpModes)
                  (
                    value: m,
                    label: m.isEmpty ? appLocalizations.noneOption : m,
                  ),
              ],
              onChanged: (value) => setState(() => _xhttpMode = value ?? ''),
            ),
            const SizedBox(height: 8),
            _CollapsibleSection(
              title: appLocalizations.xhttpAdvanced,
              initiallyExpanded: _xhttpAdvancedExpanded,
              onExpansionChanged: (v) =>
                  setState(() => _xhttpAdvancedExpanded = v),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _buildTextField(
                    _xhttpHeadersController,
                    'Headers (Key: Value)',
                    minLines: 3,
                    maxLines: 6,
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_type == 'anytls')
          _buildTextField(_sniController, appLocalizations.sni),
        if (_type == 'nowhere') ...[
          _buildDropdown(
            label: appLocalizations.nowhereVersion,
            value: _nowhereVersion,
            items: [
              for (final version in _nowhereVersions)
                (value: version, label: 'Nowhere ${version.substring(2)}'),
            ],
            onChanged: (value) => setState(() {
              final version = value ?? 'nw3';
              if (version == _nowhereVersion) return;
              _nowhereVersion = version;
              // Morph follows the stack default until the user toggles it.
              _morph = _isNowhere3;
              if (_isNowhere3 && _up == 'udp' && _down == 'udp') {
                _muxEnabled = false;
              }
            }),
          ),
          const SizedBox(height: 16),
          if (_isNowhere3) ...[
            _buildDropdown(
              label: appLocalizations.network,
              value: _nowhereNet,
              items: const [
                (value: 'tcp', label: 'TCP'),
                (value: 'udp', label: 'UDP'),
              ],
              onChanged: (value) =>
                  setState(() => _nowhereNet = value ?? 'tcp'),
            ),
            const SizedBox(height: 16),
            _buildDropdown(
              label: appLocalizations.udpMode,
              value: _nowhereUDPMode,
              items: const [
                (value: 'socket', label: 'Socket (socket)'),
                (value: 'target', label: 'Target (target)'),
              ],
              onChanged: (value) =>
                  setState(() => _nowhereUDPMode = value ?? 'socket'),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: _buildCarrierDropdown(
                    label: appLocalizations.up,
                    value: _up,
                    onChanged: (value) => setState(() {
                      _up = value ?? 'udp';
                      if (_up == 'udp' && _down == 'udp') {
                        _muxEnabled = false;
                      }
                    }),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildCarrierDropdown(
                    label: appLocalizations.down,
                    value: _down,
                    onChanged: (value) => setState(() {
                      _down = value ?? 'udp';
                      if (_up == 'udp' && _down == 'udp') {
                        _muxEnabled = false;
                      }
                    }),
                  ),
                ),
              ],
            ),
          if (!_isNowhere3 && (_up != 'udp' || _down != 'udp')) ...[
            const SizedBox(height: 8),
            ListItem.toggle(
              title: Text(appLocalizations.mux),
              value: _muxEnabled,
              onChanged: (value) => setState(() => _muxEnabled = value),
            ),
          ],
          const SizedBox(height: 8),
          ListItem.toggle(
            title: Text(appLocalizations.morph),
            value: _morph,
            onChanged: (value) => setState(() => _morph = value),
          ),
          if (_isNowhere3) ...[
            const SizedBox(height: 16),
            _buildDropdown(
              label: appLocalizations.morphGrade,
              value: _nowhereGrade,
              items: const [
                (value: 'core', label: 'Core (core)'),
                (value: 'full', label: 'Full (full)'),
              ],
              onChanged: (value) =>
                  setState(() => _nowhereGrade = value ?? 'core'),
            ),
            const SizedBox(height: 16),
            _buildDropdown(
              label: appLocalizations.cipher,
              value: _nowhereCipher,
              items: const [
                (value: 'aes', label: 'AES-128-CTR (aes)'),
                (value: 'chacha', label: 'ChaCha20 (chacha)'),
              ],
              onChanged: (value) =>
                  setState(() => _nowhereCipher = value ?? 'aes'),
            ),
          ],
          if (!_isNowhere3 && _dedicatedTcpTcp) ...[
            const SizedBox(height: 16),
            _buildTextField(
              _poolController,
              appLocalizations.pool,
              keyboardType: TextInputType.number,
            ),
          ],
          const SizedBox(height: 16),
          _buildTextField(_sniController, appLocalizations.sni),
          ListItem.toggle(
            title: Text(appLocalizations.skipCertVerify),
            value: _skipCertVerify,
            onChanged: (value) => setState(() => _skipCertVerify = value),
          ),
        ],
        if (_type == 'hysteria2') ...[
          _buildTextField(_sniController, appLocalizations.sni),
          const SizedBox(height: 16),
          _buildTextField(_obfsController, appLocalizations.obfs),
          const SizedBox(height: 16),
          _buildTextField(
            _obfsPasswordController,
            appLocalizations.obfsPassword,
          ),
          const SizedBox(height: 16),
          _buildTextField(_alpnController, appLocalizations.alpn),
          const SizedBox(height: 16),
          _buildTextField(_fingerprintController, appLocalizations.fingerprint),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  _hysteria2UpController,
                  appLocalizations.up,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildTextField(
                  _hysteria2DownController,
                  appLocalizations.down,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCarrierDropdown({
    required String label,
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return _buildDropdown(
      label: label,
      value: value,
      items: const [(value: 'tcp', label: 'TCP'), (value: 'udp', label: 'UDP')],
      onChanged: onChanged,
    );
  }

  Widget _buildTlsFields() {
    if (_type != 'anytls' && _type != 'nowhere') {
      return const SizedBox.shrink();
    }
    final appLocalizations = context.appLocalizations;
    if (_type == 'nowhere' && _isNowhere3) {
      // Nowhere 3 pins TLS 1.3 with ALPN nw3 and has no uTLS/ECH/mTLS knobs;
      // only the leaf-certificate pin remains configurable.
      return _buildTextField(_pinController, appLocalizations.pin);
    }
    return Column(
      children: [
        if (_type != 'nowhere')
          _buildTextField(_alpnController, appLocalizations.alpn),
        const SizedBox(height: 16),
        _buildDropdown(
          label: appLocalizations.clientFingerprint,
          value: _clientFingerprintController.text,
          items: [
            for (final fp in _clientFingerprints)
              (value: fp, label: fp.isEmpty ? appLocalizations.noneOption : fp),
            if (!_clientFingerprints.contains(
                  _clientFingerprintController.text,
                ) &&
                _clientFingerprintController.text.isNotEmpty)
              (
                value: _clientFingerprintController.text,
                label: _clientFingerprintController.text,
              ),
          ],
          onChanged: (value) {
            setState(() => _clientFingerprintController.text = value ?? '');
          },
        ),
        const SizedBox(height: 16),
        _buildTextField(_fingerprintController, appLocalizations.fingerprint),
        if (_type == 'nowhere') ...[
          const SizedBox(height: 16),
          _buildTextField(_pinController, appLocalizations.pin),
        ],
        const SizedBox(height: 16),
        _buildTextField(
          _certificateController,
          appLocalizations.certificate,
          minLines: 3,
          maxLines: 6,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          _privateKeyController,
          appLocalizations.privateKey,
          minLines: 3,
          maxLines: 6,
        ),
      ],
    );
  }

  Widget _buildEchFields() {
    if (_type != 'anytls' && (_type != 'nowhere' || _isNowhere3)) {
      return const SizedBox.shrink();
    }
    final appLocalizations = context.appLocalizations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListItem.toggle(
          title: Text(appLocalizations.ech),
          value: _echEnabled,
          onChanged: (value) => setState(() => _echEnabled = value),
        ),
        if (_echEnabled) ...[
          const SizedBox(height: 12),
          _buildTextField(
            _echConfigController,
            appLocalizations.echConfig,
            minLines: 3,
            maxLines: 6,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _echQueryServerNameController,
            appLocalizations.echQueryServerName,
          ),
        ],
      ],
    );
  }

  Widget _buildAdvancedFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
        ListItem.toggle(
          title: Text(appLocalizations.udp),
          value: _udp,
          onChanged: (value) => setState(() {
            _udp = value;
            _udpTouched = true;
          }),
        ),
        if (_type == 'easytier') ...[
          const SizedBox(height: 8),
          _buildEasyTierAdvancedFields(),
        ],
        if (_type == 'vless') ...[
          const SizedBox(height: 8),
          _buildDropdown(
            label: appLocalizations.packetEncoding,
            value: _packetEncoding,
            items: [
              (value: '', label: appLocalizations.noneOption),
              (value: 'packet', label: 'packet'),
              (value: 'xudp', label: 'xudp'),
            ],
            onChanged: (value) => setState(() => _packetEncoding = value ?? ''),
          ),
        ],
        if (_type == 'trojan' || _type == 'anytls' || _type == 'hysteria2')
          ListItem.toggle(
            title: Text(appLocalizations.skipCertVerify),
            value: _skipCertVerify,
            onChanged: (value) => setState(() => _skipCertVerify = value),
          ),
        if (_type == 'anytls' || _type == 'nowhere') ...[
          const SizedBox(height: 16),
          _buildProtocolSpecificAdvancedFields(),
        ],
      ],
    );
  }

  Widget _buildProtocolSpecificAdvancedFields() {
    final appLocalizations = context.appLocalizations;
    return switch (_type) {
      'anytls' => Column(
        children: [
          _buildTextField(
            _idleSessionCheckIntervalController,
            appLocalizations.idleSessionCheckInterval,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _idleSessionTimeoutController,
            appLocalizations.idleSessionTimeout,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _minIdleSessionController,
            appLocalizations.minIdleSession,
            keyboardType: TextInputType.number,
          ),
        ],
      ),
      'nowhere' => Column(
        children: [
          if (!_isNowhere3) ...[
            ListItem.toggle(
              title: Text(appLocalizations.prewarmOnStart),
              value: _prewarmOnStart,
              onChanged: (value) => setState(() => _prewarmOnStart = value),
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _maxConcurrentDialsController,
              appLocalizations.maxConcurrentDials,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _warmBackoffInitialController,
              appLocalizations.warmBackoffInitial,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              _warmBackoffMaxController,
              appLocalizations.warmBackoffMax,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
          ],
          _buildTextField(_dialerProxyController, appLocalizations.dialerProxy),
          const SizedBox(height: 16),
          _buildTextField(
            _congestionControllerController,
            appLocalizations.congestionController,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            _cwndController,
            appLocalizations.cwnd,
            keyboardType: TextInputType.number,
          ),
        ],
      ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final isManualEditable =
        widget.proxy == null || _manualProxyTypeSet.contains(_type);
    if (!isManualEditable) {
      return Scaffold(
        title: appLocalizations.editLocalProxy,
        body: AppBarClearance(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GlyphIcon(AppGlyphs.info, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    '${_type.toUpperCase()}: '
                    '${appLocalizations.localProxyProtocolReimportOnly}',
                    textAlign: TextAlign.center,
                    style: AppTextStyle.body.of(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      title: widget.proxy == null
          ? appLocalizations.addLocalProxy
          : appLocalizations.editLocalProxy,
      confirmationAction: IconButtonData(
        glyph: AppGlyphs.check,
        onPressed: _handleSave,
        tooltip: appLocalizations.save,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(
            16,
          ).copyWith(top: context.contentTopPadding, bottom: 88),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: _protocolLabel()),
            ),
            const SizedBox(height: 16),
            _buildCommonFields(),
            if (_type == 'easytier') ...[
              const SizedBox(height: 24),
              _buildEasyTierIdentityFields(),
            ] else ...[
              const SizedBox(height: 24),
              Text(
                appLocalizations.protocolAuth,
                style: AppTextStyle.subheadline.of(context, emphasized: true),
              ),
              const SizedBox(height: 12),
              _buildAuthFields(),
              if (_type != 'sudoku') ...[
                const SizedBox(height: 24),
                Text(
                  appLocalizations.transportSettings,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                const SizedBox(height: 12),
                _buildTransportFields(),
              ],
              if (_type == 'anytls') ...[
                const SizedBox(height: 24),
                Text(
                  appLocalizations.tls,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                const SizedBox(height: 12),
                _buildTlsFields(),
                const SizedBox(height: 8),
                _CollapsibleSection(
                  title: appLocalizations.ech,
                  children: [_buildEchFields(), const SizedBox(height: 8)],
                ),
              ],
              if (_type == 'nowhere') ...[
                const SizedBox(height: 24),
                _CollapsibleSection(
                  title: appLocalizations.tls,
                  children: [
                    const SizedBox(height: 12),
                    _buildTlsFields(),
                    if (!_isNowhere3) ...[
                      const SizedBox(height: 8),
                      _CollapsibleSection(
                        title: appLocalizations.ech,
                        children: [
                          _buildEchFields(),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
              if (_type == 'sudoku') ...[
                const SizedBox(height: 24),
                Text(
                  appLocalizations.advancedSettings,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                const SizedBox(height: 12),
                _buildSudokuFields(),
              ],
            ],
            if (_type != 'ssh') ...[
              const SizedBox(height: 8),
              _CollapsibleSection(
                title: appLocalizations.advancedSettings,
                children: [_buildAdvancedFields(), const SizedBox(height: 8)],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CollapsibleSection extends StatefulWidget {
  final String title;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;
  final List<Widget> children;

  const _CollapsibleSection({
    required this.title,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    required this.children,
  });

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _expanded = widget.initiallyExpanded;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    widget.onExpansionChanged?.call(_expanded);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListItem(
          padding: const EdgeInsets.symmetric(vertical: 8),
          title: Text(
            widget.title,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
          trailing: GlyphIcon(
            _expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown,
          ),
          onTap: _toggle,
        ),
        if (_expanded) ...widget.children,
      ],
    );
  }
}
