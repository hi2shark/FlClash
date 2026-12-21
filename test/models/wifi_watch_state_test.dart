import 'dart:convert';

import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

void main() {
  test('Wi-Fi watch state round-trips native JSON', () {
    const state = WifiWatchState(
      ssid: 'Office',
      rssi: -52,
      validated: true,
      wifiPresent: true,
      suspended: true,
      pendingSuspendDeadline: 123456,
    );
    final restored = WifiWatchState.fromJson(
      jsonDecode(jsonEncode(state.toJson())) as Map<String, Object?>,
    );
    expect(restored, state);
  });

  test('missing native Wi-Fi fields decode to fail-open defaults', () {
    expect(WifiWatchState.fromJson(const {}), const WifiWatchState());
  });
}
