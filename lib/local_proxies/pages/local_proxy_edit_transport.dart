part of 'local_proxy_edit_page.dart';

mixin _LocalProxyEditTransport
    on _LocalProxyEditState, _LocalProxyEditFields, _LocalProxyEditConfig {
  Widget _buildTransportFields() {
    if (_type == 'socks5') return _buildSocksTransportFields();
    if (_type == 'ssh') return _buildSshTransportFields();
    if (_isTransportProtocol) return _buildVlessTrojanTransportFields();
    return Column(
      children: [
        _buildNowhereTransportFields(),
        _buildHysteria2TransportFields(),
      ],
    );
  }

  Widget _buildSocksTransportFields() {
    final appLocalizations = context.appLocalizations;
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
          _buildTextField(_fingerprintController, appLocalizations.fingerprint),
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

  Widget _buildSshTransportFields() {
    final appLocalizations = context.appLocalizations;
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

  Widget _buildVlessTrojanTransportFields() {
    return Column(
      children: [
        _buildVlessTrojanTlsFields(),
        _buildVlessTrojanNetworkFields(),
      ],
    );
  }

  Widget _buildVlessTrojanTlsFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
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
          _buildTextField(_fingerprintController, appLocalizations.fingerprint),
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
      ],
    );
  }

  Widget _buildVlessTrojanNetworkFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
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
            onChanged: (value) => setState(() => _httpMethod = value ?? 'GET'),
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
                (value: m, label: m.isEmpty ? appLocalizations.noneOption : m),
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

  Widget _buildNowhereTransportFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
        if (_type == 'nowhere') ...[
          _buildDropdown(
            label: appLocalizations.network,
            value: _nowhereNet,
            items: const [
              (value: 'tcp', label: 'TCP'),
              (value: 'udp', label: 'UDP'),
            ],
            onChanged: (value) => setState(() => _nowhereNet = value ?? 'tcp'),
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
          const SizedBox(height: 8),
          ListItem.toggle(
            title: Text(appLocalizations.morph),
            value: _morph,
            onChanged: (value) => setState(() => _morph = value),
          ),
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
          const SizedBox(height: 16),
          _buildTextField(_sniController, appLocalizations.sni),
          ListItem.toggle(
            title: Text(appLocalizations.skipCertVerify),
            value: _skipCertVerify,
            onChanged: (value) => setState(() => _skipCertVerify = value),
          ),
        ],
      ],
    );
  }

  Widget _buildHysteria2TransportFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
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

  Widget _buildTlsFields() {
    if (_type != 'anytls' && _type != 'nowhere') {
      return const SizedBox.shrink();
    }
    final appLocalizations = context.appLocalizations;
    if (_type == 'nowhere') {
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
    if (_type != 'anytls') {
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
    switch (_type) {
      case 'anytls':
        return Column(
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
        );
      case 'nowhere':
        return Column(
          children: [
            _buildTextField(
              _dialerProxyController,
              appLocalizations.dialerProxy,
            ),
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
        );
      default:
        return const SizedBox.shrink();
    }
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
                  children: [const SizedBox(height: 12), _buildTlsFields()],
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
