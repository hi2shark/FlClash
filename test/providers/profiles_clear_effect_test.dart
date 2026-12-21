import 'dart:io';

import 'package:fl_clash/common/path.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:riverpod/riverpod.dart';

import '../helpers/app_paths.dart';
import '../helpers/core_mocks.dart';

void main() {
  test('clearEffect removes the derived local-proxy source', () async {
    final root = Directory.systemTemp.createTempSync('profiles_clear_effect');
    addTearDown(() => root.deleteSync(recursive: true));
    await useAppPaths(root);
    final mocks = coreMocks();
    when(() => mocks.api.clearEffect(7)).thenAnswer((_) async {});
    final container = ProviderContainer(
      overrides: [coreHandlerProvider.overrideWithValue(mocks.controller)],
    );
    addTearDown(container.dispose);
    final paths = await Future.wait([
      appPath.getProfilePath('7'),
      appPath.getProfileSourcePath('7'),
      appPath.getProfileSourcePath('7_local'),
    ]);
    for (final path in paths) {
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync('proxies: []');
    }

    await container.read(profilesActionProvider.notifier).clearEffect(7);

    for (final path in paths) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
    verify(() => mocks.api.clearEffect(7)).called(1);
  });
}
