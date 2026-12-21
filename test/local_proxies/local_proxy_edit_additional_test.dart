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

import '../helpers/app_paths.dart';
import '../helpers/glyph_finders.dart';
import '../helpers/test_app.dart';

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

  setUpAll(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'flclash_local_proxy_edit_test_',
    );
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
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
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
