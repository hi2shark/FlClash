import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

final _packages = [
  const Package(
    packageName: 'com.example.browser',
    label: 'Browser',
    system: false,
    internet: true,
    lastUpdateTime: 0,
  ),
];

class _TestSystemAction extends SystemAction {
  bool installedAppsPermissionGranted = true;
  int loadCount = 0;
  List<Package> grantedPackages = const [];

  @override
  Future<List<Package>> getPackages() async {
    loadCount++;
    if (installedAppsPermissionGranted && grantedPackages.isNotEmpty) {
      ref.read(packagesProvider.notifier).value = grantedPackages;
    }
    return ref.read(packagesProvider);
  }

  @override
  Future<bool> isInstalledAppsPermissionGranted() async =>
      installedAppsPermissionGranted;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late _TestSystemAction systemAction;

  setUp(() {
    systemAction = _TestSystemAction();
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(TestProfiles.new),
        systemActionProvider.overrideWith(() => systemAction),
      ],
    );
    globalState.container = container;
    container.read(packagesProvider.notifier).value = [];
  });

  tearDown(() => container.dispose());

  void seedAccessControl(AccessControlProps props) {
    container.read(vpnSettingProvider.notifier).value = const VpnProps()
        .copyWith(accessControlProps: props);
  }

  Future<void> pumpAccessView(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    container
        .read(viewSizeProvider.notifier)
        .update((_) => const Size(1400, 1400));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: AccessView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 301));
  }

  Future<void> teardownView(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets(
    'skips loading packages while disabled and loads once turned on',
    (tester) async {
      systemAction.grantedPackages = _packages;
      seedAccessControl(const AccessControlProps());

      await pumpAccessView(tester);
      expect(systemAction.loadCount, 0);

      await tester.tap(
        find.widgetWithText(TonalButton, currentAppLocalizations.turnOn),
      );
      await tester.pumpAndSettle();

      expect(systemAction.loadCount, 1);
      expect(find.text('Browser'), findsOneWidget);
      await teardownView(tester);
    },
  );

  testWidgets('shows the permission prompt only after access is enabled', (
    tester,
  ) async {
    systemAction.installedAppsPermissionGranted = false;
    seedAccessControl(const AccessControlProps());

    await pumpAccessView(tester);
    expect(systemAction.loadCount, 0);
    expect(find.text('App list permission required'), findsNothing);
    expect(
      find.widgetWithText(TonalButton, currentAppLocalizations.turnOn),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(TonalButton, currentAppLocalizations.turnOn),
    );
    await tester.pumpAndSettle();

    expect(systemAction.loadCount, 0);
    expect(find.text('App list permission required'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Authorize'), findsOneWidget);
    await teardownView(tester);
  });

  testWidgets('reloads packages after returning with permission granted', (
    tester,
  ) async {
    systemAction.installedAppsPermissionGranted = false;
    systemAction.grantedPackages = _packages;
    seedAccessControl(const AccessControlProps(enable: true));

    await pumpAccessView(tester);
    expect(systemAction.loadCount, 0);

    container.read(appVisibleProvider.notifier).value = false;
    systemAction.installedAppsPermissionGranted = true;
    container.read(appVisibleProvider.notifier).value = true;
    await tester.pumpAndSettle();

    expect(systemAction.loadCount, 1);
    expect(find.text('Browser'), findsOneWidget);
    await teardownView(tester);
  });
}
