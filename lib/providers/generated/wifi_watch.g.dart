// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../wifi_watch.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(nativeWifiWatch)
final nativeWifiWatchProvider = NativeWifiWatchProvider._();

final class NativeWifiWatchProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  NativeWifiWatchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nativeWifiWatchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nativeWifiWatchHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return nativeWifiWatch(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$nativeWifiWatchHash() => r'e465b64be90dc0cec12e03cc4c964247e82c88d4';

@ProviderFor(WifiWatch)
final wifiWatchProvider = WifiWatchProvider._();

final class WifiWatchProvider
    extends $NotifierProvider<WifiWatch, WifiWatchState> {
  WifiWatchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'wifiWatchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$wifiWatchHash();

  @$internal
  @override
  WifiWatch create() => WifiWatch();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WifiWatchState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WifiWatchState>(value),
    );
  }
}

String _$wifiWatchHash() => r'63306384b53840938a5cd20cd4ee3ab9f4809ad6';

abstract class _$WifiWatch extends $Notifier<WifiWatchState> {
  WifiWatchState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WifiWatchState, WifiWatchState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WifiWatchState, WifiWatchState>,
              WifiWatchState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
