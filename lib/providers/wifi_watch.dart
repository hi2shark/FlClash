import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/wifi_watch.g.dart';

@Riverpod(keepAlive: true)
bool nativeWifiWatch(Ref ref) => system.isAndroid;

@Riverpod(keepAlive: true)
class WifiWatch extends _$WifiWatch {
  @override
  WifiWatchState build() => const WifiWatchState();

  void update(Map<String, dynamic> json) {
    state = WifiWatchState.fromJson(json);
  }
}
