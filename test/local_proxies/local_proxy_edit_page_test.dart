import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/local_proxies/pages/local_proxy_edit_page.dart';
import 'package:fl_clash/local_proxies/services/local_proxy_store.dart';
import 'package:fl_clash/models/local_proxy.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../helpers/app_paths.dart';
import '../helpers/glyph_finders.dart';
import '../helpers/test_app.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String root;

  _FakePathProvider(this.root);

  @override
  Future<String?> getApplicationSupportPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => path.join(root, 'temp');

  @override
  Future<String?> getApplicationCachePath() async => path.join(root, 'cache');

  @override
  Future<String?> getDownloadsPath() async => path.join(root, 'downloads');

  @override
  Future<String?> getLibraryPath() async => root;

  @override
  Future<String?> getExternalStoragePath() async => null;

  @override
  Future<List<String>?> getExternalCachePaths() async => null;

  @override
  Future<List<String>?> getExternalStoragePaths({
    StorageDirectory? type,
  }) async => null;
}

Widget _wrap(Widget child) {
  return TestApp(
    locale: const Locale('en'),
    wrapInProviderScope: true,
    homeBuilder: (page) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => page),
      ],
    ),
    child: child,
  );
}

LocalProxy _proxy({
  required int id,
  required String name,
  required String type,
  required Map<String, dynamic> config,
  bool enabled = true,
  List<String> tags = const [],
  int? sortIndex,
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime.utc(2026, 1, 2);
  return LocalProxy(
    id: id,
    name: name,
    type: type,
    enabled: enabled,
    config: config,
    tags: tags,
    sortIndex: sortIndex,
    createdAt: created,
    updatedAt: created,
  );
}

Finder _field(String label) {
  return find.byKey(ValueKey('field:$label'));
}

TextEditingController _fieldController(WidgetTester tester, String label) {
  return tester.widget<TextFormField>(_field(label)).controller!;
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final finder = _field(label);
  await _scrollTo(tester, finder);
  await tester.enterText(finder, value);
}

Future<void> _pumpFrames(WidgetTester tester, {int count = 10}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapSave(
  WidgetTester tester, {
  bool expectStoreChange = true,
}) async {
  final dynamic onPressed = tester
      .widget<IconButton>(find.widgetWithGlyph(IconButton, AppGlyphs.check))
      .onPressed!;
  await tester.runAsync(() async {
    final result = onPressed();
    if (result is! Future) {
      if (expectStoreChange) {
        fail('The save callback must expose its asynchronous result.');
      }
      return;
    }
    await result.timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw TimeoutException(
        'Saving the local proxy did not complete within 10 seconds.',
      ),
    );
  });
  await _pumpFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDirectory;
  late PathProviderPlatform originalPathProvider;

  setUpAll(() async {
    originalPathProvider = PathProviderPlatform.instance;
    tempDirectory = await Directory.systemTemp.createTemp(
      'flclash_local_proxy_edit_test_',
    );
    PathProviderPlatform.instance = _FakePathProvider(tempDirectory.path);
    // The fake rebinds appPath only before its first ask, which a bundle-mate
    // may already have made; the seam rebinds regardless.
    await useAppPaths(tempDirectory);
    expect(
      await appPath.homeDirPath.timeout(const Duration(seconds: 10)),
      tempDirectory.path,
    );
  });

  setUp(() async {
    final storeFile = File(path.join(tempDirectory.path, 'local_proxies.json'));
    if (await storeFile.exists()) {
      await storeFile.delete();
    }
    localProxyStore.resetForTest();
    await localProxyStore.init().timeout(const Duration(seconds: 10));
  });

  tearDown(() {
    localProxyStore.resetForTest();
  });

  tearDownAll(() async {
    try {
      if (await tempDirectory.exists()) {
        await tempDirectory.delete(recursive: true);
      }
    } finally {
      PathProviderPlatform.instance = originalPathProvider;
    }
  });

  testWidgets('initializes SOCKS5 fields and saves kebab-case config', (
    tester,
  ) async {
    final original = _proxy(
      id: 11,
      name: 'Existing SOCKS5',
      type: 'socks5',
      enabled: false,
      tags: ['manual'],
      sortIndex: 7,
      config: {
        'name': 'Existing SOCKS5',
        'type': 'socks5',
        'server': 'socks.example.com',
        'port': 1080,
        'username': 'alice',
        'password': 'secret',
        'tls': true,
        'udp': false,
        'skip-cert-verify': true,
        'fingerprint': 'chrome',
        'certificate': 'CERTIFICATE',
        'private-key': 'PRIVATE KEY',
        'tfo': true,
        'mptcp': true,
        'interface-name': 'eth0',
        'routing-mark': 123,
        'ip-version': 'ipv4',
        'dialer-proxy': 'CHAIN',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(tester.takeException(), isNull);
    await _scrollTo(tester, _field('Username'));
    expect(_fieldController(tester, 'Username').text, 'alice');
    await _scrollTo(tester, _field('Password'));
    expect(_fieldController(tester, 'Password').text, 'secret');
    await _scrollTo(tester, _field('Fingerprint'));
    expect(_fieldController(tester, 'Fingerprint').text, 'chrome');
    await _scrollTo(tester, _field('Certificate'));
    expect(_fieldController(tester, 'Certificate').text, 'CERTIFICATE');
    await _scrollTo(tester, _field('Private key'));
    expect(_fieldController(tester, 'Private key').text, 'PRIVATE KEY');

    await _tapSave(tester);

    expect(localProxyStore.proxies, hasLength(1));
    final saved = localProxyStore.proxies.single;
    expect(saved.id, original.id);
    expect(saved.enabled, isFalse);
    expect(saved.tags, ['manual']);
    expect(saved.sortIndex, storedBeforeEdit.sortIndex);
    expect(saved.config, {
      'name': 'Existing SOCKS5',
      'type': 'socks5',
      'server': 'socks.example.com',
      'port': 1080,
      'udp': false,
      'username': 'alice',
      'password': 'secret',
      'tls': true,
      'skip-cert-verify': true,
      'fingerprint': 'chrome',
      'certificate': 'CERTIFICATE',
      'private-key': 'PRIVATE KEY',
      'tfo': true,
      'mptcp': true,
      'interface-name': 'eth0',
      'routing-mark': 123,
      'ip-version': 'ipv4',
      'dialer-proxy': 'CHAIN',
    });
    expect(saved.config.containsKey('skipCertVerify'), isFalse);
    expect(saved.config.containsKey('privateKey'), isFalse);
  });

  testWidgets('clears SOCKS5 TLS fields when TLS is disabled', (tester) async {
    final original = _proxy(
      id: 15,
      name: 'TLS SOCKS5',
      type: 'socks5',
      config: {
        'name': 'TLS SOCKS5',
        'type': 'socks5',
        'server': '127.0.0.1',
        'port': 1080,
        'username': 'alice',
        'password': 'secret',
        'tls': true,
        'skip-cert-verify': true,
        'fingerprint': 'chrome',
        'certificate': 'CERTIFICATE',
        'private-key': 'PRIVATE KEY',
        'tfo': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    await _scrollTo(tester, find.text('TLS'));
    final tlsTile = find
        .ancestor(of: find.text('TLS'), matching: find.byType(ListItem))
        .first;
    final tlsSwitch = tester.widget<Switch>(
      find.descendant(of: tlsTile, matching: find.byType(Switch)),
    );
    tlsSwitch.onChanged!(false);
    await _pumpFrames(tester);
    await _tapSave(tester);

    final saved = localProxyStore.proxies.single;
    expect(saved.config['tls'], isFalse);
    for (final key in [
      'skip-cert-verify',
      'fingerprint',
      'certificate',
      'private-key',
    ]) {
      expect(saved.config.containsKey(key), isFalse);
    }
    expect(saved.config['tfo'], isTrue);
  });

  testWidgets('rejects SOCKS5 password without username', (tester) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'socks5')),
    );
    await _pumpFrames(tester);

    await _enterField(tester, 'Name', 'Password-only SOCKS5');
    await _enterField(tester, 'Server', '127.0.0.1');
    await _enterField(tester, 'Port', '1080');
    await _enterField(tester, 'Password', 'secret');

    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);
  });

  testWidgets('requires SOCKS5 TLS certificate and private key together', (
    tester,
  ) async {
    final original = _proxy(
      id: 14,
      name: 'TLS SOCKS5',
      type: 'socks5',
      config: {
        'name': 'TLS SOCKS5',
        'type': 'socks5',
        'server': '127.0.0.1',
        'port': 1080,
        'username': 'alice',
        'password': 'secret',
        'tls': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    await _enterField(tester, 'Certificate', 'CERTIFICATE');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, hasLength(1));
    expect(
      localProxyStore.proxies.single.config.containsKey('certificate'),
      isFalse,
    );

    await _enterField(tester, 'Certificate', '');
    await _enterField(tester, 'Private key', 'PRIVATE KEY');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, hasLength(1));
    expect(
      localProxyStore.proxies.single.config.containsKey('private-key'),
      isFalse,
    );

    await _enterField(tester, 'Certificate', 'CERTIFICATE');
    await _tapSave(tester);
    expect(localProxyStore.proxies, hasLength(1));
    expect(localProxyStore.proxies.single.config['certificate'], 'CERTIFICATE');
    expect(localProxyStore.proxies.single.config['private-key'], 'PRIVATE KEY');
  });

  testWidgets('preserves missing SOCKS5 udp when editing', (tester) async {
    final original = _proxy(
      id: 13,
      name: 'Imported SOCKS5',
      type: 'socks5',
      config: {
        'name': 'Imported SOCKS5',
        'type': 'socks5',
        'server': 'socks.example.com',
        'port': 1080,
        'username': 'alice',
        'password': 'secret',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);
    await _tapSave(tester);

    final saved = localProxyStore.proxies.single;
    expect(saved.config.containsKey('udp'), isFalse);
  });

  testWidgets('initializes SSH multiline fields and omits UDP when editing', (
    tester,
  ) async {
    final original = _proxy(
      id: 12,
      name: 'Existing SSH',
      type: 'ssh',
      config: {
        'name': 'Existing SSH',
        'type': 'ssh',
        'server': 'ssh.example.com',
        'port': 22,
        'username': 'root',
        'password': 'secret',
        'private-key': 'PRIVATE KEY\nBODY',
        'private-key-passphrase': 'phrase',
        'host-key': [
          'ssh-ed25519 AAAAfirst comment',
          'ssh-rsa AAAAsecond comment',
        ],
        'host-key-algorithms': ['ssh-ed25519', 'rsa-sha2-512'],
        'udp': true,
        'tfo': true,
        'mptcp': true,
        'interface-name': 'eth0',
        'routing-mark': 123,
        'ip-version': 'ipv4',
        'dialer-proxy': 'CHAIN',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(tester.takeException(), isNull);
    expect(_fieldController(tester, 'Username').text, 'root');
    expect(_fieldController(tester, 'Private key passphrase').text, 'phrase');
    await tester.scrollUntilVisible(
      _field('Host key'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      _fieldController(tester, 'Host key').text,
      'ssh-ed25519 AAAAfirst comment\nssh-rsa AAAAsecond comment',
    );
    expect(
      _fieldController(tester, 'Host key algorithms').text,
      'ssh-ed25519\nrsa-sha2-512',
    );
    await _enterField(
      tester,
      'Host key algorithms',
      'ssh-ed25519, rsa-sha2-512， ecdsa-sha2-nistp256\nssh-dss',
    );
    expect(find.text('UDP'), findsNothing);
    expect(find.text('Advanced settings'), findsNothing);

    await _tapSave(tester);

    final saved = localProxyStore.proxies.single;
    expect(saved.id, original.id);
    expect(saved.config['private-key-passphrase'], 'phrase');
    expect(saved.config['host-key'], [
      'ssh-ed25519 AAAAfirst comment',
      'ssh-rsa AAAAsecond comment',
    ]);
    expect(saved.config['host-key-algorithms'], [
      'ssh-ed25519',
      'rsa-sha2-512',
      'ecdsa-sha2-nistp256',
      'ssh-dss',
    ]);
    expect(saved.config.containsKey('udp'), isFalse);
    expect(saved.config['tfo'], isTrue);
    expect(saved.config['mptcp'], isTrue);
    expect(saved.config['interface-name'], 'eth0');
    expect(saved.config['routing-mark'], 123);
    expect(saved.config['ip-version'], 'ipv4');
    expect(saved.config['dialer-proxy'], 'CHAIN');
    expect(saved.config.keys, everyElement(isNot(contains('Key'))));
    expect(saved.config.containsKey('privateKeyPassphrase'), isFalse);
    expect(saved.config.containsKey('hostKey'), isFalse);
    expect(saved.config.containsKey('hostKeyAlgorithms'), isFalse);
  });

  testWidgets('canonicalizes legacy SSH camelCase fields on save', (
    tester,
  ) async {
    final original = _proxy(
      id: 16,
      name: 'Legacy SSH',
      type: 'ssh',
      config: {
        'name': 'Legacy SSH',
        'type': 'ssh',
        'server': 'ssh.example.com',
        'port': 22,
        'username': 'root',
        'password': 'secret',
        'privateKey': 'LEGACY PRIVATE KEY',
        'privateKeyPassphrase': 'legacy phrase',
        'hostKey': ['ssh-ed25519 LEGACY comment'],
        'hostKeyAlgorithms': ['ssh-ed25519'],
        'udp': false,
        'tfo': true,
        'mptcp': true,
        'interface-name': 'eth0',
        'routing-mark': 123,
        'ip-version': 'ipv4',
        'dialer-proxy': 'CHAIN',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(_fieldController(tester, 'Private key').text, 'LEGACY PRIVATE KEY');
    expect(
      _fieldController(tester, 'Private key passphrase').text,
      'legacy phrase',
    );
    await tester.scrollUntilVisible(
      _field('Host key'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      _fieldController(tester, 'Host key').text,
      'ssh-ed25519 LEGACY comment',
    );
    expect(_fieldController(tester, 'Host key algorithms').text, 'ssh-ed25519');

    await _tapSave(tester);

    final saved = localProxyStore.proxies.single;
    expect(saved.config['private-key'], 'LEGACY PRIVATE KEY');
    expect(saved.config['private-key-passphrase'], 'legacy phrase');
    expect(saved.config['host-key'], ['ssh-ed25519 LEGACY comment']);
    expect(saved.config['host-key-algorithms'], ['ssh-ed25519']);
    expect(saved.config.containsKey('udp'), isFalse);
    expect(saved.config['tfo'], isTrue);
    expect(saved.config['mptcp'], isTrue);
    expect(saved.config['interface-name'], 'eth0');
    expect(saved.config['routing-mark'], 123);
    expect(saved.config['ip-version'], 'ipv4');
    expect(saved.config['dialer-proxy'], 'CHAIN');
    for (final key in [
      'privateKey',
      'privateKeyPassphrase',
      'hostKey',
      'hostKeyAlgorithms',
    ]) {
      expect(saved.config.containsKey(key), isFalse, reason: key);
    }
  });

  testWidgets('validates SSH username, authentication, and passphrase', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'ssh')),
    );
    await _pumpFrames(tester);

    await _enterField(tester, 'Name', 'New SSH');
    await _enterField(tester, 'Server', '127.0.0.1');
    await _enterField(tester, 'Port', '22');

    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);

    await _enterField(tester, 'Username', 'root');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);

    await _enterField(tester, 'Private key passphrase', 'phrase');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);

    await _enterField(tester, 'Private key', 'PRIVATE KEY');
    await _tapSave(tester);
    expect(localProxyStore.proxies, hasLength(1));
    expect(localProxyStore.proxies.single.config['private-key'], 'PRIVATE KEY');
    expect(
      localProxyStore.proxies.single.config['private-key-passphrase'],
      'phrase',
    );
  });

  testWidgets('saves EasyTier overlay config without server or port', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'easytier')),
    );
    await _pumpFrames(tester);

    await _enterField(tester, 'Name', 'Home EasyTier');
    await _enterField(tester, 'Network name', 'example');
    await _enterField(tester, 'Network secret', 'secret');
    await _enterField(
      tester,
      'Peers',
      'tcp://192.0.2.10:11010\nudp://192.0.2.11:11010',
    );

    await _tapSave(tester);

    expect(localProxyStore.proxies, hasLength(1));
    final saved = localProxyStore.proxies.single;
    expect(saved.type, 'easytier');
    expect(saved.config['name'], 'Home EasyTier');
    expect(saved.config['type'], 'easytier');
    expect(saved.config['network-name'], 'example');
    expect(saved.config['network-secret'], 'secret');
    expect(saved.config['peers'], [
      'tcp://192.0.2.10:11010',
      'udp://192.0.2.11:11010',
    ]);
    expect(saved.config.containsKey('server'), isFalse);
    expect(saved.config.containsKey('port'), isFalse);
    expect(saved.config.containsKey('udp'), isFalse);
  });

  testWidgets('validates EasyTier network name and peers', (tester) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'easytier')),
    );
    await _pumpFrames(tester);

    await _enterField(tester, 'Name', 'Incomplete EasyTier');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);

    await _enterField(tester, 'Network name', 'example');
    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);

    await _enterField(tester, 'Peers', 'tcp://192.0.2.10:11010');
    await _tapSave(tester);
    expect(localProxyStore.proxies, hasLength(1));
    expect(localProxyStore.proxies.single.config['network-name'], 'example');
  });

  testWidgets('round-trips an existing EasyTier proxy', (tester) async {
    final original = _proxy(
      id: 42,
      name: 'Existing EasyTier',
      type: 'easytier',
      config: {
        'name': 'Existing EasyTier',
        'type': 'easytier',
        'network-name': 'example',
        'network-secret': 'secret',
        'hostname': 'mihomo',
        'ipv4': '10.144.0.1/24',
        'peers': ['tcp://192.0.2.10:11010'],
        'udp': true,
        'dialer-proxy': 'ss1',
        'interface-name': 'WLAN',
        'routing-mark': 6666,
        'ip-version': 'ipv4-prefer',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(_fieldController(tester, 'Network name').text, 'example');
    expect(_fieldController(tester, 'Network secret').text, 'secret');
    expect(_fieldController(tester, 'Hostname').text, 'mihomo');
    expect(_fieldController(tester, 'Overlay IPv4').text, '10.144.0.1/24');
    expect(_fieldController(tester, 'Peers').text, 'tcp://192.0.2.10:11010');

    await _tapSave(tester);

    final saved = localProxyStore.proxies.single;
    expect(saved.config['network-name'], 'example');
    expect(saved.config['hostname'], 'mihomo');
    expect(saved.config['ipv4'], '10.144.0.1/24');
    expect(saved.config['peers'], ['tcp://192.0.2.10:11010']);
    expect(saved.config['udp'], isTrue);
    expect(saved.config['dialer-proxy'], 'ss1');
    expect(saved.config['interface-name'], 'WLAN');
    expect(saved.config['routing-mark'], 6666);
    expect(saved.config['ip-version'], 'ipv4-prefer');
    expect(saved.config.containsKey('server'), isFalse);
    expect(saved.config.containsKey('port'), isFalse);
  });

  testWidgets('round-trips Nowhere morph when enabled', (tester) async {
    final original = _proxy(
      id: 21,
      name: 'Nowhere Node',
      type: 'nowhere',
      config: {
        'name': 'Nowhere Node',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 2077,
        'password': 'secret',
        'udp': true,
        'up': 'udp',
        'down': 'udp',
        'alpn': ['nw2'],
        'morph': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(_fieldController(tester, 'Share key (shared key)').text, 'secret');
    expect(find.text('Morph'), findsOneWidget);

    await _tapSave(tester);
    expect(localProxyStore.proxies.single.config['morph'], isTrue);
    expect(localProxyStore.proxies.single.config['alpn'], ['nw2']);
  });

  testWidgets('keeps an explicit Nowhere morph false on save', (tester) async {
    final original = _proxy(
      id: 22,
      name: 'Nowhere Morph Off',
      type: 'nowhere',
      config: {
        'name': 'Nowhere Morph Off',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 2077,
        'password': 'secret',
        'udp': true,
        'up': 'udp',
        'down': 'udp',
        'alpn': ['nw2'],
        'morph': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    final morphTile = find
        .ancestor(of: find.text('Morph'), matching: find.byType(ListItem))
        .first;
    final morphSwitch = tester.widget<Switch>(
      find.descendant(of: morphTile, matching: find.byType(Switch)),
    );
    morphSwitch.onChanged!(false);
    await _pumpFrames(tester);
    await _tapSave(tester);
    expect(localProxyStore.proxies.single.config['morph'], isFalse);
    expect(localProxyStore.proxies.single.config.containsKey('grade'), isFalse);
    expect(
      localProxyStore.proxies.single.config.containsKey('cipher'),
      isFalse,
    );
    expect(
      localProxyStore.proxies.single.config.containsKey('udp-mode'),
      isFalse,
    );
  });

  testWidgets(
    'round-trips Nowhere 3 transport, grade, cipher, udp-mode, and morph',
    (tester) async {
      final original = _proxy(
        id: 23,
        name: 'Nowhere 3 Node',
        type: 'nowhere',
        config: {
          'name': 'Nowhere 3 Node',
          'type': 'nowhere',
          'server': 'example.com',
          'port': 2077,
          'password': '0123456789abcdef0123456789abcdef',
          'udp': true,
          'alpn': ['nw3'],
          'net': 'udp',
          'grade': 'full',
          'cipher': 'chacha',
          'udp-mode': 'target',
          'morph': false,
        },
      );
      await tester.runAsync(() => localProxyStore.add(original));
      final storedBeforeEdit = localProxyStore.proxies.single;

      await tester.pumpWidget(
        _wrap(LocalProxyEditPage(proxy: storedBeforeEdit)),
      );
      await _pumpFrames(tester);

      expect(
        _fieldController(tester, 'Share key (shared key)').text,
        '0123456789abcdef0123456789abcdef',
      );
      expect(find.text('Morph Grade'), findsOneWidget);
      expect(find.text('Full (full)'), findsOneWidget);
      expect(find.text('Cipher'), findsOneWidget);
      expect(find.text('ChaCha20 (chacha)'), findsOneWidget);
      expect(find.text('UDP Mode'), findsOneWidget);
      expect(find.text('Target (target)'), findsOneWidget);
      expect(find.text('Morph'), findsOneWidget);
      expect(find.text('Up'), findsNothing);
      expect(find.text('Down'), findsNothing);

      await _tapSave(tester);
      final saved = localProxyStore.proxies.single.config;
      expect(saved['alpn'], ['nw3']);
      expect(saved['net'], 'udp');
      expect(saved['grade'], 'full');
      expect(saved['cipher'], 'chacha');
      expect(saved['udp-mode'], 'target');
      expect(saved['morph'], isFalse);
      expect(saved.containsKey('up'), isFalse);
      expect(saved.containsKey('down'), isFalse);
      expect(saved.containsKey('mux'), isFalse);
    },
  );

  testWidgets('clears udp-mode when a Nowhere 3 node switches to Nowhere 2', (
    tester,
  ) async {
    final original = _proxy(
      id: 25,
      name: 'Nowhere Switch Node',
      type: 'nowhere',
      config: {
        'name': 'Nowhere Switch Node',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 2077,
        'password': '0123456789abcdef0123456789abcdef',
        'udp': true,
        'alpn': ['nw3'],
        'net': 'tcp',
        'grade': 'full',
        'cipher': 'chacha',
        'udp-mode': 'target',
        'morph': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    final versionRow = find.ancestor(
      of: find.text('Nowhere 3'),
      matching: find.byType(ListItem<String>),
    );
    final versionValue = find.descendant(
      of: versionRow,
      matching: find.text('Nowhere 3'),
    );
    await _scrollTo(tester, versionRow);
    await _pumpFrames(tester);
    await tester.tap(versionValue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nowhere 2'));
    await tester.pumpAndSettle();

    await _tapSave(tester);
    final saved = localProxyStore.proxies.single.config;
    expect(saved['alpn'], ['nw2']);
    expect(saved.containsKey('udp-mode'), isFalse);
    expect(saved.containsKey('grade'), isFalse);
    expect(saved.containsKey('cipher'), isFalse);
  });

  testWidgets(
    'defaults new Nowhere 3 nodes to core grade, aes cipher, and socket udp-mode',
    (tester) async {
      await tester.pumpWidget(
        _wrap(const LocalProxyEditPage(initialType: 'nowhere')),
      );
      await _pumpFrames(tester);

      await _enterField(tester, 'Name', 'Fresh NW3');
      await _enterField(tester, 'Server', 'example.com');
      await _enterField(tester, 'Port', '2077');
      await _enterField(
        tester,
        'Share key (shared key)',
        '0123456789abcdef0123456789abcdef',
      );
      expect(find.text('Core (core)'), findsOneWidget);
      expect(find.text('AES-128-CTR (aes)'), findsOneWidget);
      expect(find.text('Socket (socket)'), findsOneWidget);

      await _tapSave(tester);
      final saved = localProxyStore.proxies.single.config;
      expect(saved['alpn'], ['nw3']);
      expect(saved['grade'], 'core');
      expect(saved['cipher'], 'aes');
      expect(saved['udp-mode'], 'socket');
    },
  );

  testWidgets('rejects Nowhere 3 keys that are not 32 hex characters', (
    tester,
  ) async {
    final original = _proxy(
      id: 24,
      name: 'Nowhere 3 Bad Key',
      type: 'nowhere',
      config: {
        'name': 'Nowhere 3 Bad Key',
        'type': 'nowhere',
        'server': 'example.com',
        'port': 2077,
        'password': 'secret',
        'udp': true,
        'alpn': ['nw3'],
        'net': 'tcp',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies.single.config['password'], 'secret');
  });

  testWidgets('disposes all added controllers without an exception', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'ssh')),
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
  });
  testWidgets('initializes Sudoku fields and saves the config', (tester) async {
    final original = _proxy(
      id: 31,
      name: 'Existing Sudoku',
      type: 'sudoku',
      config: {
        'name': 'Existing Sudoku',
        'type': 'sudoku',
        'server': 'sudoku.example.com',
        'port': 443,
        'key': '0123456789abcdef0123456789abcdef',
        'aead-method': 'chacha20-poly1305',
        'table-type': 'prefer_entropy',
        'padding-min': 3,
        'padding-max': 9,
        'custom-table': 'xpxvvpvv',
        'custom-tables': ['aaaa', 'bbbb'],
        'enable-pure-downlink': true,
        'multiplex': 'auto',
        'http-mask': true,
        'http-mask-mode': 'stream',
        'http-mask-tls': true,
        'http-mask-host': 'cdn.example.com',
        'path-root': 'tunnel',
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final stored = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: stored)));
    await _pumpFrames(tester);

    expect(tester.takeException(), isNull);
    expect(
      _fieldController(tester, 'Sudoku key').text,
      '0123456789abcdef0123456789abcdef',
    );
    expect(_fieldController(tester, 'Custom table').text, 'xpxvvpvv');
    expect(_fieldController(tester, 'Custom tables').text, 'aaaa\nbbbb');
    expect(_fieldController(tester, 'Padding min').text, '3');
    expect(_fieldController(tester, 'Padding max').text, '9');
    expect(_fieldController(tester, 'HTTP mask host').text, 'cdn.example.com');
    expect(_fieldController(tester, 'Path root').text, 'tunnel');

    await _tapSave(tester);

    final config = localProxyStore.proxies.single.config;
    expect(config['key'], '0123456789abcdef0123456789abcdef');
    expect(config['aead-method'], 'chacha20-poly1305');
    expect(config['table-type'], 'prefer_entropy');
    expect(config['multiplex'], 'auto');
    expect(config['padding-min'], 3);
    expect(config['padding-max'], 9);
    expect(config['custom-table'], 'xpxvvpvv');
    expect(config['custom-tables'], ['aaaa', 'bbbb']);
    expect(config['enable-pure-downlink'], true);
    expect(config['http-mask'], true);
    expect(config['http-mask-mode'], 'stream');
    expect(config['http-mask-tls'], true);
    expect(config['http-mask-host'], 'cdn.example.com');
    expect(config['path-root'], 'tunnel');
  });

  testWidgets('requires the Sudoku key', (tester) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'sudoku')),
    );
    await _pumpFrames(tester);

    await _tapSave(tester, expectStoreChange: false);
    expect(localProxyStore.proxies, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
