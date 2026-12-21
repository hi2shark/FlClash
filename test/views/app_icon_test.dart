import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/views/theme_preview.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
    container.read(viewSizeProvider.notifier).value = const Size(1400, 2400);
  });

  tearDown(() => container.dispose());

  Future<void> pumpThemeView(
    WidgetTester tester, {
    required bool supportsAppIcon,
  }) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(child: ThemeView(supportsAppIcon: supportsAppIcon)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('switches between auto, light and dark when supported', (
    tester,
  ) async {
    await pumpThemeView(tester, supportsAppIcon: true);

    final group = find.ancestor(
      of: find.text('App icon'),
      matching: find.byType(PreviewChoiceGroup<AppIconMode>),
    );
    Finder choice(String label) =>
        find.descendant(of: group, matching: find.text(label)).last;

    expect(container.read(themeSettingProvider).appIconMode, AppIconMode.auto);

    await tester.tap(choice('Light'));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).appIconMode, AppIconMode.light);

    await tester.tap(choice('Dark'));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).appIconMode, AppIconMode.dark);

    await tester.tap(choice('Auto'));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).appIconMode, AppIconMode.auto);
  });

  testWidgets('hides the icon choices when unsupported', (tester) async {
    await pumpThemeView(tester, supportsAppIcon: false);

    expect(find.text('App icon'), findsNothing);
  });
}
