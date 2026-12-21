import 'dart:async';

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/plugins/battery.dart';
import 'package:fl_clash/plugins/wifi_ssid.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/on_demand.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/riverpod.dart';

class _AndroidBatteryOptimizationIgnored extends BatteryOptimizationIgnored {
  @override
  BatteryOptimization? get plugin => BatteryOptimization.instance;
}

void main() {
  setUpAll(() {
    wifiSsidManager.resetForTesting(const AndroidWifiSsidHost());
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('location permission', () {
    const channel = MethodChannel('$packageName/wifi_ssid');
    late ProviderContainer container;
    late List<String> calls;

    void answer(Future<Object?> Function(MethodCall call) handler) {
      messenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call.method);
        return handler(call);
      });
    }

    ProviderContainer excluding(List<String> ssids) {
      return ProviderContainer(
        overrides: [excludeSSIDsProvider.overrideWithValue(ssids)],
      );
    }

    LocationPermissions notifier() {
      return container.read(locationPermissionsProvider.notifier);
    }

    setUp(() {
      calls = [];
      container = excluding(const ['Office Wi-Fi']);
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      container.dispose();
    });

    test(
      'refresh checks permission state without silently prompting',
      () async {
        answer((_) async => 1);

        await notifier().refresh();

        expect(calls, ['checkPermission']);
        expect(
          container.read(locationPermissionsProvider),
          WifiSsidPermission.denied,
        );
      },
    );

    test('a Developer build neither checks nor requests location', () async {
      container.dispose();
      container = ProviderContainer(
        overrides: [
          excludeSSIDsProvider.overrideWithValue(const ['Office Wi-Fi']),
          isDeveloperBuildProvider.overrideWithValue(true),
        ],
      );
      answer((_) async => 0);

      await notifier().refresh();

      expect(calls, isEmpty);
      expect(
        container.read(locationPermissionsProvider),
        WifiSsidPermission.denied,
      );
    });

    test('refresh updates state when location permission is granted', () async {
      answer((_) async => 0);

      await notifier().refresh();

      expect(calls, ['checkPermission']);
      expect(
        container.read(locationPermissionsProvider),
        WifiSsidPermission.granted,
      );
    });

    test('a check keeps a permanent denial until it sees the grant', () async {
      container.dispose();
      container = excluding(const []);
      var checked = 1;
      answer(
        (call) async => switch (call.method) {
          'requestPermission' => 2,
          _ => checked,
        },
      );

      await notifier().request();
      await notifier().refresh();
      expect(
        container.read(locationPermissionsProvider),
        WifiSsidPermission.permanentlyDenied,
      );

      checked = 0;
      await notifier().refresh();
      expect(
        container.read(locationPermissionsProvider),
        WifiSsidPermission.granted,
      );
    });

    test('a request made while one is showing answers null', () async {
      final prompt = Completer<Object?>();
      answer((_) => prompt.future);

      final first = notifier().request();
      final second = await notifier().request();
      prompt.complete(0);

      expect(second, isNull);
      expect(await first, WifiSsidPermission.granted);
      expect(calls, ['requestPermission']);
    });
  });

  group('background location permission', () {
    const channel = MethodChannel('$packageName/wifi_ssid');
    late ProviderContainer container;
    late List<String> calls;

    void answer(Future<Object?> Function(MethodCall call) handler) {
      messenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call.method);
        return handler(call);
      });
    }

    BackgroundLocationPermissions notifier() {
      return container.read(backgroundLocationPermissionsProvider.notifier);
    }

    setUp(() {
      calls = [];
      container = ProviderContainer();
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      container.dispose();
    });

    test('refresh checks without prompting and follows a grant', () async {
      var checked = 1;
      answer((_) async => checked);

      await notifier().refresh();
      expect(calls, ['checkBackgroundPermission']);
      expect(
        container.read(backgroundLocationPermissionsProvider),
        WifiSsidPermission.denied,
      );

      checked = 0;
      await notifier().refresh();
      expect(
        container.read(backgroundLocationPermissionsProvider),
        WifiSsidPermission.granted,
      );
      expect(calls, ['checkBackgroundPermission', 'checkBackgroundPermission']);
    });

    test(
      'a Developer build neither checks nor requests background location',
      () async {
        container.dispose();
        container = ProviderContainer(
          overrides: [isDeveloperBuildProvider.overrideWithValue(true)],
        );
        answer((_) async => 0);

        await notifier().refresh();
        await notifier().request();

        expect(calls, isEmpty);
        expect(
          container.read(backgroundLocationPermissionsProvider),
          WifiSsidPermission.denied,
        );
      },
    );

    test(
      'keeps a permanent denial until granted and deduplicates requests',
      () async {
        var checked = 1;
        final prompt = Completer<Object?>();
        answer(
          (call) => switch (call.method) {
            'requestBackgroundPermission' => prompt.future,
            _ => Future<Object?>.value(checked),
          },
        );
        final background = notifier();

        final first = background.request();
        final second = await background.request();
        prompt.complete(2);

        expect(second, isNull);
        expect(await first, WifiSsidPermission.permanentlyDenied);

        await background.refresh();
        expect(
          container.read(backgroundLocationPermissionsProvider),
          WifiSsidPermission.permanentlyDenied,
        );

        checked = 0;
        await background.refresh();
        expect(
          container.read(backgroundLocationPermissionsProvider),
          WifiSsidPermission.granted,
        );
      },
    );
  });

  group('battery optimization', () {
    const methodChannel = MethodChannel('$packageName/battery');
    const eventChannel = EventChannel('$packageName/battery/optimization');
    late ProviderContainer container;
    late List<String> calls;
    late MockStreamHandlerEventSink events;
    late bool listening;

    void answer(Future<Object?> Function(MethodCall call) handler) {
      messenger.setMockMethodCallHandler(methodChannel, (call) {
        calls.add(call.method);
        return handler(call);
      });
    }

    Future<void> watch() async {
      container.listen(batteryOptimizationIgnoredProvider, (_, _) {});
      await pumpEventQueue();
    }

    bool? ignored() => container.read(batteryOptimizationIgnoredProvider).value;

    setUp(() {
      calls = [];
      listening = false;
      messenger.setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            listening = true;
            events = sink;
            sink.success(false);
          },
          onCancel: (_) => listening = false,
        ),
      );
      container = ProviderContainer(
        overrides: [
          batteryOptimizationIgnoredProvider.overrideWith(
            _AndroidBatteryOptimizationIgnored.new,
          ),
        ],
      );
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(methodChannel, null);
      messenger.setMockStreamHandler(eventChannel, null);
      container.dispose();
    });

    test('follows the allowlist while watched and stops after', () async {
      await watch();
      expect(ignored(), isFalse);

      events.success(true);
      await pumpEventQueue();
      expect(ignored(), isTrue);

      container.dispose();
      await pumpEventQueue();
      expect(listening, isFalse);
      container = ProviderContainer();
    });

    test(
      'a request waits for the user and the answer comes from the stream',
      () async {
        answer((_) async {
          events.success(true);
          return null;
        });
        await watch();

        await container
            .read(batteryOptimizationIgnoredProvider.notifier)
            .request();
        await pumpEventQueue();

        expect(calls, ['requestIgnoreOptimizations']);
        expect(ignored(), isTrue);
      },
    );

    test('a second tap while the prompt is up asks once', () async {
      final prompt = Completer<Object?>();
      answer((_) => prompt.future);
      await watch();
      final notifier = container.read(
        batteryOptimizationIgnoredProvider.notifier,
      );

      final first = notifier.request();
      await notifier.request();
      prompt.complete();
      await first;

      expect(calls, ['requestIgnoreOptimizations']);
    });

    test('coming back to the app leaves the state to the stream', () async {
      answer((_) async => null);
      await watch();

      container.read(appVisibleProvider.notifier).value = false;
      container.read(appVisibleProvider.notifier).value = true;
      await pumpEventQueue();

      expect(calls, isEmpty);
      expect(ignored(), isFalse);
    });

    test('a platform without the prompt counts as exempt', () async {
      container.dispose();
      container = ProviderContainer();

      await watch();

      expect(ignored(), isTrue);
      expect(listening, isFalse);
    });
  });
}
