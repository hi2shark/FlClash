import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  test('Android suspension follows the native watch, not the Dart SSID', () {
    final container = ProviderContainer(
      overrides: [nativeWifiWatchProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);

    expect(container.read(suspendProvider), isFalse);
    container.read(wifiWatchProvider.notifier).update({
      'ssid': 'Office',
      'validated': true,
      'wifiPresent': true,
      'suspended': true,
    });

    expect(container.read(suspendProvider), isTrue);
    expect(container.read(wifiWatchProvider).ssid, 'Office');

    container.read(wifiWatchProvider.notifier).update({
      'ssid': 'Office',
      'suspended': false,
    });
    expect(container.read(suspendProvider), isFalse);
  });
}
