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
        'password': '0123456789abcdef0123456789abcdef',
        'udp': true,
        'alpn': ['nw3'],
        'morph': true,
      },
    );
    await tester.runAsync(() => localProxyStore.add(original));
    final storedBeforeEdit = localProxyStore.proxies.single;

    await tester.pumpWidget(_wrap(LocalProxyEditPage(proxy: storedBeforeEdit)));
    await _pumpFrames(tester);

    expect(
      _fieldController(tester, 'Share key (shared key)').text,
      '0123456789abcdef0123456789abcdef',
    );
    expect(find.text('Morph'), findsOneWidget);

    await _tapSave(tester);
    expect(localProxyStore.proxies.single.config['morph'], isTrue);
    expect(localProxyStore.proxies.single.config['alpn'], ['nw3']);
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
        'password': '0123456789abcdef0123456789abcdef',
        'udp': true,
        'alpn': ['nw3'],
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
    expect(localProxyStore.proxies.single.config['grade'], 'core');
    expect(localProxyStore.proxies.single.config['cipher'], 'aes');
    expect(localProxyStore.proxies.single.config['udp-mode'], 'socket');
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

  testWidgets('has no Nowhere version selector or NW2 fields', (tester) async {
    await tester.pumpWidget(
      _wrap(const LocalProxyEditPage(initialType: 'nowhere')),
    );
    await _pumpFrames(tester);
    expect(find.text('Version'), findsNothing);
    expect(find.text('Nowhere 2'), findsNothing);
    expect(find.text('Up'), findsNothing);
    expect(find.text('Down'), findsNothing);
    expect(find.text('Mux'), findsNothing);
    expect(find.text('Pool'), findsNothing);
    expect(find.text('Certificate'), findsNothing);
    expect(find.text('Private Key'), findsNothing);
    expect(find.text('ECH'), findsNothing);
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
}
