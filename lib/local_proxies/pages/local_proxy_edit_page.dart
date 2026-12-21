import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

part 'local_proxy_edit_state.dart';
part 'local_proxy_edit_config.dart';
part 'local_proxy_edit_fields.dart';
part 'local_proxy_edit_transport.dart';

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

class _LocalProxyEditPageState extends State<LocalProxyEditPage>
    with
        _LocalProxyEditState,
        _LocalProxyEditConfig,
        _LocalProxyEditFields,
        _LocalProxyEditTransport {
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
