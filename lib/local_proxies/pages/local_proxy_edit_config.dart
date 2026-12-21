part of 'local_proxy_edit_page.dart';

mixin _LocalProxyEditConfig on _LocalProxyEditState {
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
    _applyAuthConfig(base);
    _applyServiceConfig(base);
    return base;
  }

  void _applyAuthConfig(Map<String, dynamic> base) {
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
    }
  }

  void _applyServiceConfig(Map<String, dynamic> base) {
    switch (_type) {
      case 'nowhere':
        base['password'] = _keyController.text;
        base['alpn'] = ['nw3'];
        _applySni(base);
        base['skip-cert-verify'] = _skipCertVerify;
        if (_pinController.text.trim().isNotEmpty) {
          base['pin'] = _pinController.text.trim();
        }
        base['net'] = _nowhereNet;
        base['morph'] = _morph;
        base['grade'] = _nowhereGrade;
        base['cipher'] = _nowhereCipher;
        base['udp-mode'] = _nowhereUDPMode;
        _applyNowhereDialerAndCongestion(base);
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
        if (!_isNowhere3ServiceKey(_keyController.text)) {
          return appLocalizations.localProxyNowhereKeyInvalidNw3;
        }
        final pin = _pinController.text.trim();
        if (pin.isNotEmpty &&
            pin != 'none' &&
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(pin)) {
          return appLocalizations.localProxyNowherePinInvalid;
        }
        final congestion = _congestionControllerController.text.trim();
        if (!const {'', 'bbr', 'cubic', 'reno'}.contains(congestion)) {
          return appLocalizations.localProxyNowhereCongestionInvalid;
        }
        if (!_isValidNonNegativeInteger(_cwndController)) {
          return appLocalizations.localProxyNowhereAdvancedInvalid;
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
}
