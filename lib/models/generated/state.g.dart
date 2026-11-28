// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../state.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SharedState _$SharedStateFromJson(Map<String, dynamic> json) => _SharedState(
  setupParams: json['setupParams'] == null
      ? null
      : SetupParams.fromJson(json['setupParams'] as Map<String, dynamic>),
  vpnOptions: json['vpnOptions'] == null
      ? null
      : VpnOptions.fromJson(json['vpnOptions'] as Map<String, dynamic>),
  stopTip: json['stopTip'] as String,
  startTip: json['startTip'] as String,
  localNetworkTip: json['localNetworkTip'] as String,
  currentProfileName: json['currentProfileName'] as String,
  stopText: json['stopText'] as String,
  suspendedText: json['suspendedText'] as String? ?? 'Suspended...',
  onlyStatisticsProxy: json['onlyStatisticsProxy'] as bool,
  showStopAction: json['showStopAction'] as bool? ?? true,
  suspendOnWifiSsids:
      (_readSuspendOnWifiSsids(json, 'suspendOnWifiSsids') as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  mitm: json['mitm'] as bool? ?? false,
  allowLan: json['allowLan'] as bool? ?? false,
  bypassPrivateRoute: json['bypassPrivateRoute'] as bool? ?? true,
);

Map<String, dynamic> _$SharedStateToJson(_SharedState instance) =>
    <String, dynamic>{
      'setupParams': ?instance.setupParams,
      'vpnOptions': instance.vpnOptions,
      'stopTip': instance.stopTip,
      'startTip': instance.startTip,
      'localNetworkTip': instance.localNetworkTip,
      'currentProfileName': instance.currentProfileName,
      'stopText': instance.stopText,
      'suspendedText': instance.suspendedText,
      'onlyStatisticsProxy': instance.onlyStatisticsProxy,
      'showStopAction': instance.showStopAction,
      'suspendOnWifiSsids': instance.suspendOnWifiSsids,
      'mitm': instance.mitm,
      'allowLan': instance.allowLan,
      'bypassPrivateRoute': instance.bypassPrivateRoute,
    };
