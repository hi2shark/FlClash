// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../state.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SharedState _$SharedStateFromJson(Map<String, dynamic> json) => _SharedState(
  vpnOptions: json['vpnOptions'] == null
      ? null
      : VpnOptions.fromJson(json['vpnOptions'] as Map<String, dynamic>),
  stopTip: json['stopTip'] as String,
  startTip: json['startTip'] as String,
  currentProfileName: json['currentProfileName'] as String,
  stopText: json['stopText'] as String,
  onlyStatisticsProxy: json['onlyStatisticsProxy'] as bool,
  showStopAction: json['showStopAction'] as bool? ?? true,
  mitm: json['mitm'] as bool? ?? false,
  suspendedText: json['suspendedText'] as String? ?? 'Suspended…',
  suspendOnWifiSsids:
      (json['suspendOnWifiSsids'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  allowLan: json['allowLan'] as bool? ?? false,
  bypassPrivateRoute: json['bypassPrivateRoute'] as bool? ?? true,
  externalController: json['externalController'] as String? ?? '',
  externalControllerCors: json['externalControllerCors'] as bool? ?? false,
);

Map<String, dynamic> _$SharedStateToJson(_SharedState instance) =>
    <String, dynamic>{
      'vpnOptions': instance.vpnOptions,
      'stopTip': instance.stopTip,
      'startTip': instance.startTip,
      'currentProfileName': instance.currentProfileName,
      'stopText': instance.stopText,
      'onlyStatisticsProxy': instance.onlyStatisticsProxy,
      'showStopAction': instance.showStopAction,
      'mitm': instance.mitm,
      'suspendedText': instance.suspendedText,
      'suspendOnWifiSsids': instance.suspendOnWifiSsids,
      'allowLan': instance.allowLan,
      'bypassPrivateRoute': instance.bypassPrivateRoute,
      'externalController': instance.externalController,
      'externalControllerCors': instance.externalControllerCors,
    };

_WifiWatchState _$WifiWatchStateFromJson(Map<String, dynamic> json) =>
    _WifiWatchState(
      ssid: json['ssid'] as String?,
      rssi: (json['rssi'] as num?)?.toInt(),
      validated: json['validated'] as bool? ?? false,
      wifiPresent: json['wifiPresent'] as bool? ?? false,
      suspended: json['suspended'] as bool? ?? false,
      pendingSuspendDeadline: (json['pendingSuspendDeadline'] as num?)?.toInt(),
    );

Map<String, dynamic> _$WifiWatchStateToJson(_WifiWatchState instance) =>
    <String, dynamic>{
      'ssid': instance.ssid,
      'rssi': instance.rssi,
      'validated': instance.validated,
      'wifiPresent': instance.wifiPresent,
      'suspended': instance.suspended,
      'pendingSuspendDeadline': instance.pendingSuspendDeadline,
    };
