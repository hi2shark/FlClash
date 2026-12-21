import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/plugins/battery.dart';
import 'package:fl_clash/plugins/wifi_ssid.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'app.dart';

part 'generated/on_demand.g.dart';

@Riverpod(keepAlive: true)
class LocationPermissions extends _$LocationPermissions {
  bool _requesting = false;

  @override
  WifiSsidPermission build() => WifiSsidPermission.denied;

  /// Only a request can tell a permanent denial apart, so a check leaves that
  /// answer in place until it sees the grant.
  Future<void> refresh() async {
    if (ref.read(isDeveloperBuildProvider)) {
      return;
    }
    final WifiSsidPermission permission;
    try {
      permission = await wifiSsidManager.checkPermission();
    } catch (error) {
      commonPrint.log(
        'checkPermission error $error',
        logLevel: LogLevel.warning,
      );
      return;
    }
    if (permission == WifiSsidPermission.granted ||
        state != WifiSsidPermission.permanentlyDenied) {
      state = permission;
    }
  }

  /// Null while another request is showing.
  Future<WifiSsidPermission?> request() async {
    if (_requesting || ref.read(isDeveloperBuildProvider)) {
      return null;
    }
    _requesting = true;
    try {
      final permission = await wifiSsidManager.requestPermission();
      state = permission;
      return permission;
    } finally {
      _requesting = false;
    }
  }
}

@Riverpod(keepAlive: true)
class BackgroundLocationPermissions extends _$BackgroundLocationPermissions
    with AutoDisposeNotifierMixin {
  bool _requesting = false;

  @override
  WifiSsidPermission build() => WifiSsidPermission.denied;

  Future<void> refresh() async {
    if (ref.read(isDeveloperBuildProvider)) {
      return;
    }
    final WifiSsidPermission permission;
    try {
      permission = await wifiSsidManager.checkBackgroundPermission();
    } catch (error) {
      commonPrint.log(
        'checkBackgroundPermission error $error',
        logLevel: LogLevel.warning,
      );
      return;
    }
    if (permission == WifiSsidPermission.granted ||
        state != WifiSsidPermission.permanentlyDenied) {
      state = permission;
    }
  }

  Future<WifiSsidPermission?> request() async {
    if (_requesting || ref.read(isDeveloperBuildProvider)) {
      return null;
    }
    _requesting = true;
    try {
      final permission = await wifiSsidManager.requestBackgroundPermission();
      state = permission;
      return permission;
    } finally {
      _requesting = false;
    }
  }
}

@riverpod
class BatteryOptimizationIgnored extends _$BatteryOptimizationIgnored {
  bool _requesting = false;

  @protected
  BatteryOptimization? get plugin => batteryOptimization;

  @override
  Stream<bool> build() => plugin?.onChanged ?? Stream.value(true);

  Future<void> request() async {
    final plugin = this.plugin;
    if (plugin == null || _requesting) {
      return;
    }
    _requesting = true;
    try {
      await plugin.requestIgnore();
    } on PlatformException catch (error) {
      commonPrint.log(
        'requestIgnoreOptimizations error $error',
        logLevel: LogLevel.warning,
      );
    } finally {
      _requesting = false;
    }
  }
}
