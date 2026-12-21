import 'dart:convert';

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _WifiWatchListener with ServiceListener {
  final states = <WifiWatchState>[];

  @override
  void onWifiWatchState(WifiWatchState state) => states.add(state);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = '$packageName/service';
  const channel = MethodChannel(channelName);
  const codec = StandardMethodCodec();
  const payload =
      '{"ssid":"Office","rssi":-52,"validated":true,'
      '"wifiPresent":true,"suspended":true}';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(Service.resetInstance);

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('reads and decodes the current native state', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => jsonDecode(payload),
    );

    final state = await Service().getWifiWatchState();
    expect(state.ssid, 'Office');
    expect(state.rssi, -52);
    expect(state.validated, isTrue);
    expect(state.wifiPresent, isTrue);
    expect(state.suspended, isTrue);
  });

  test('dispatches native state events to listeners', () async {
    final listener = _WifiWatchListener();
    Service().addListener(listener);
    addTearDown(() => Service().removeListener(listener));

    await messenger.handlePlatformMessage(
      channelName,
      codec.encodeMethodCall(const MethodCall('wifiWatchState', payload)),
      null,
    );

    expect(listener.states.single.ssid, 'Office');
    expect(listener.states.single.suspended, isTrue);
  });
}
