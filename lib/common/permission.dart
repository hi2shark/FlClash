import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';

class Permissions {
  static Permissions? _instance;

  Permissions._internal();

  factory Permissions() {
    _instance ??= Permissions._internal();
    return _instance!;
  }

  void check() {
    checkBackgroundLocationPermissions();
  }

  Future<void> checkBackgroundLocationPermissions() async {
    if (!system.isAndroid) {
      return;
    }
    await globalState.container
        .read(backgroundLocationPermissionsProvider.notifier)
        .refresh();
  }
}

final permissions = Permissions();
