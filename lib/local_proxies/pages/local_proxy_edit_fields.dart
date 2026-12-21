part of 'local_proxy_edit_page.dart';

mixin _LocalProxyEditFields on _LocalProxyEditState {
  String _protocolLabel() {
    final l10n = context.appLocalizations;
    return switch (_type) {
      'ss' => l10n.ss,
      'socks5' => l10n.socks5,
      'ssh' => l10n.ssh,
      'vless' => l10n.vless,
      'trojan' => l10n.trojan,
      'anytls' => l10n.anytls,
      'nowhere' => '${l10n.nowhere} 3',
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
    return Column(
      children: [
        _buildEasyTierNetworkFields(),
        _buildEasyTierModeFields(),
        _buildEasyTierSystemFields(),
      ],
    );
  }

  Widget _buildEasyTierNetworkFields() {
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
      ],
    );
  }

  Widget _buildEasyTierModeFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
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
      ],
    );
  }

  Widget _buildEasyTierSystemFields() {
    final appLocalizations = context.appLocalizations;
    return Column(
      children: [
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
}
