import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/custom_proxy_names.dart';
import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

const _key = '0123456789abcdef0123456789abcdef';
const _pin = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

CustomProxy _proxy(Map<String, Object?> definition) =>
    CustomProxy(id: 1, definition: definition);

void main() {
  group('Nowhere NW3', () {
    test('new proxies carry the NW3 defaults and no NW2 options', () {
      final proxy = _proxy({'name': 'nw', 'type': 'ss'}).withType('nowhere');
      expect(proxy.definition['net'], 'tcp');
      expect(proxy.definition['morph'], isTrue);
      expect(proxy.definition['cipher'], 'aes');
      expect(proxy.definition['grade'], 'core');
      expect(proxy.definition['udp-mode'], 'socket');
      expect(proxy.definition['cwnd'], 0);
      expect(proxy.definition['pin'], '');
      expect(proxy.definition['sni'], '');
      expect(proxy.requiredKeys, {'server', 'port', 'password'});
      expect(proxy.fields, [ProxyField.password]);
      expect(proxy.options.map((field) => field.path.single), [
        'cipher',
        'net',
        'morph',
        'grade',
        'udp-mode',
        'sni',
        'pin',
        'alpn',
        'skip-cert-verify',
        'congestion-controller',
        'cwnd',
        'tfo',
      ]);
      expect(
        proxy.options
            .map((field) => field.path.single)
            .toSet()
            .intersection(nowhereNw2OnlyKeys),
        isEmpty,
      );
      expect(
        (proxy.nowhereIssues.single as CoreRejectedIssue).message,
        contains('password'),
      );
    });

    test('non-default NW3 fields survive editing and round-trip', () {
      final proxy = CustomProxy.fromDefinition({
        'name': 'nw',
        'type': 'nowhere',
        'server': 'portal.example',
        'port': 443,
        'password': _key,
        'net': 'udp',
        'morph': false,
        'cipher': 'chacha',
        'grade': 'full',
        'udp-mode': 'target',
        'sni': 'portal.example',
        'pin': _pin,
        'skip-cert-verify': true,
        'congestion-controller': 'cubic',
        'cwnd': 16,
        'alpn': ['nw3'],
        'tfo': true,
      });
      expect(proxy.nowhereIssues, isEmpty);
      expect(proxy.definition['net'], 'udp');
      expect(proxy.definition['morph'], isFalse);
      expect(proxy.definition['cipher'], 'chacha');
      expect(proxy.definition['grade'], 'full');
      expect(proxy.definition['udp-mode'], 'target');
      expect(proxy.definition['skip-cert-verify'], isTrue);
      expect(proxy.definition['congestion-controller'], 'cubic');
      expect(proxy.definition['cwnd'], 16);
      expect(proxy.definition['tfo'], isTrue);
      expect(proxy.choicesOf(ProxyField.congestionController), [
        '',
        'bbr',
        'cubic',
        'reno',
      ]);
      final restored = CustomProxy.fromJson(proxy.toJson());
      expect(restored.nowhereIssues, isEmpty);
      expect(restored.definition, proxy.definition);
    });

    test('none pin and sni become empty values', () {
      final proxy = CustomProxy.fromDefinition({
        'type': 'nowhere',
        'password': _key,
        'pin': 'none',
        'sni': 'none',
      });
      expect(proxy.definition['pin'], '');
      expect(proxy.definition['sni'], '');
      expect(proxy.nowhereIssues, isEmpty);
    });

    test('direct construction allows omitted cwnd', () {
      final proxy = _proxy({'type': 'nowhere', 'password': _key});
      expect(proxy.nowhereIssues, isEmpty);
    });

    test('direct construction rejects non-list and non-string ALPN', () {
      for (final alpn in [
        123,
        true,
        'nw3',
        [],
        ['nw3', 123],
        [123],
      ]) {
        final proxy = _proxy({
          'type': 'nowhere',
          'password': _key,
          'alpn': alpn,
        });
        expect(
          (proxy.nowhereIssues.single as CoreRejectedIssue).message,
          contains('alpn'),
          reason: '$alpn',
        );
      }
    });

    test('direct construction rejects non-string sni', () {
      for (final sni in [
        123,
        true,
        ['portal.example'],
      ]) {
        final proxy = _proxy({'type': 'nowhere', 'password': _key, 'sni': sni});
        expect(
          (proxy.nowhereIssues.single as CoreRejectedIssue).message,
          contains('sni'),
          reason: '$sni',
        );
      }
    });

    test('NW2 keys are stripped regardless of case', () {
      final proxy = CustomProxy.fromDefinition({
        'type': 'nowhere',
        'password': _key,
        for (final key in nowhereNw2OnlyKeys) key.toUpperCase(): 'nw2',
      });
      expect(proxy.definition.keys.where(nowhereNw2OnlyKeys.contains), isEmpty);
      expect(proxy.nowhereIssues, isEmpty);
      final switched = _proxy({
        'type': 'ss',
        'password': _key,
        for (final key in nowhereNw2OnlyKeys) key.toUpperCase(): 'nw2',
      }).withType('nowhere');
      expect(
        switched.definition.keys.where(nowhereNw2OnlyKeys.contains),
        isEmpty,
      );
    });

    test('NW3-only choices stay unavailable to other types', () {
      final proxy = _proxy({'type': 'ss', 'password': _key});
      expect(proxy.options, isNot(contains(ProxyField.net)));
      expect(proxy.options, isNot(contains(ProxyField.grade)));
      expect(proxy.options, isNot(contains(ProxyField.udpMode)));
      expect(proxy.options, isNot(contains(ProxyField.pin)));
      expect(proxy.choicesOf(ProxyField.net), isEmpty);
      expect(proxy.choicesOf(ProxyField.grade), isEmpty);
      expect(proxy.choicesOf(ProxyField.udpMode), isEmpty);
    });

    test('rejects invalid keys, pins, ALPN and NW3 choices', () {
      final invalid = <Map<String, Object>>[
        {'password': 'ABC0123456789abcdef0123456789abcdef'},
        {'password': '01'},
        {'pin': List.filled(32, 'AB').join()},
        {'pin': 'ab'},
        {
          'alpn': ['nw2'],
        },
        {
          'alpn': ['h2'],
        },
        {
          'alpn': ['nw3', 'h2'],
        },
        {'net': 'both'},
        {'cipher': 'AES'},
        {'grade': 'FULL'},
        {'udp-mode': 'flow'},
        {'congestion-controller': 'vegas'},
        {'cwnd': -1},
        {'cwnd': 0x100000000},
        {'cwnd': '16'},
        {'morph': 'false'},
        {'skip-cert-verify': 'true'},
        {'tfo': 1},
      ];
      for (final fields in invalid) {
        final proxy = CustomProxy.fromDefinition({
          'type': 'nowhere',
          'password': _key,
          ...fields,
        });
        expect(proxy.nowhereIssues, isNotEmpty, reason: '$fields');
      }
      for (final key in nowhereNw2OnlyKeys) {
        final proxy = _proxy({
          'type': 'nowhere',
          'password': _key,
          'pin': '',
          key.toUpperCase(): true,
        });
        expect(
          proxy.nowhereIssues
              .whereType<CoreRejectedIssue>()
              .singleWhere((issue) => issue.message.contains(key))
              .message,
          contains(key),
        );
      }
    });

    test('custom profile validation surfaces NW3 errors', () {
      final proxy = CustomProxy.fromDefinition({
        'name': 'nw',
        'type': 'nowhere',
      });
      final issues = customProxyIssues(
        proxy,
        proxies: [proxy],
        groupNames: const {},
      );
      expect(
        (issues.single as CoreRejectedIssue).message,
        contains('password'),
      );
    });
  });
}
