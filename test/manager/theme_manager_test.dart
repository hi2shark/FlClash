import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/theme_manager.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('syncs the launcher icon on mount and when its mode changes', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const channel = MethodChannel('$packageName/app');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          child: ThemeManager(syncAppIcon: true, child: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls.single.method, 'setLauncherIcon');
    expect(calls.single.arguments, {'mode': 'auto'});

    container
        .read(themeSettingProvider.notifier)
        .update((state) => state.copyWith(appIconMode: AppIconMode.dark));
    await tester.pumpAndSettle();
    expect(calls, hasLength(2));
    expect(calls.last.method, 'setLauncherIcon');
    expect(calls.last.arguments, {'mode': 'dark'});
  });

  testWidgets('does not sync the launcher icon when disabled', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const channel = MethodChannel('$packageName/app');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          child: ThemeManager(syncAppIcon: false, child: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('a theme setting the theme does not read keeps the same theme', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final themes = <ThemeData>[];
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, _) {
            ref.watch(themeSettingProvider);
            themes.add(watchAppTheme(ref, Brightness.dark));
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    void update(ThemeProps Function(ThemeProps props) change) {
      final notifier = container.read(themeSettingProvider.notifier);
      notifier.value = change(notifier.value);
    }

    update((props) => props.copyWith(sidebarBlur: !props.sidebarBlur));
    await tester.pump();
    update((props) => props.copyWith(pureBlack: !props.pureBlack));
    await tester.pump();

    expect(themes, hasLength(3));
    expect(themes[1], same(themes[0]));
    expect(themes[2], isNot(same(themes[1])));
  });
}
