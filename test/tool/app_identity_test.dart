import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

String _read(String path) => File(path).readAsStringSync();

YamlMap _yaml(String path) => loadYaml(_read(path)) as YamlMap;

void main() {
  test('the app keeps its name', () {
    expect(appName, 'FlClash');
    final installer = _yaml('windows/packaging/exe/make_config.yaml');
    expect(installer['display_name'], appDisplayName);
  });

  test('macOS names and labels the bundle as the package', () {
    expect(
      _read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_NAME = $appName\n'),
    );
    expect(
      _read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_BUNDLE_IDENTIFIER = $packageName\n'),
    );
    expect(
      'INFOPLIST_KEY_CFBundleDisplayName = $appDisplayName;'
          .allMatches(_read('macos/Runner.xcodeproj/project.pbxproj'))
          .length,
      3,
    );
    expect(_yaml('build_config.yaml')['core_bundle_id'], '$packageName.core');
    final dmg = _yaml('macos/packaging/dmg/make_config.yaml');
    expect(dmg['title'], appDisplayName);
    expect(
      (dmg['contents'] as YamlList).map((item) => item['path']),
      contains('$appName.app'),
    );
  });

  test('Windows names the installer, folders and data directory', () {
    const productDirectory = 'clash';
    const binary = appName;
    expect(
      _read('windows/CMakeLists.txt'),
      contains('set(BINARY_NAME "$binary")'),
    );
    final runner = _read('windows/runner/Runner.rc');
    expect(runner, contains('"FileDescription", "$appDisplayName"'));
    expect(runner, contains('"ProductName", "$productDirectory"'));
    expect(runner, contains('"OriginalFilename", "$binary.exe"'));
    expect(runner, contains('"InternalName", "clash"'));
    expect(
      _read('windows/runner/main.cpp'),
      contains('window.Create(L"$appDisplayName"'),
    );

    final installer = _yaml('windows/packaging/exe/make_config.yaml');
    expect(installer['app_name'], appDisplayName);
    expect(installer['display_name'], appDisplayName);
    expect(installer['executable_name'], '$binary.exe');
    expect(installer['app_id'], '728B3532-C74B-4870-9068-BE70FE12A3E6');
    expect(installer['install_dir_name'], isNull);
    expect(
      _read('windows/packaging/exe/inno_setup.iss'),
      contains(
        r'{userappdata}\com.follow\'
        '$productDirectory',
      ),
    );
    expect(
      _read('windows/packaging/exe/inno_setup.iss'),
      contains(r"'Software\Microsoft\Windows\CurrentVersion\Run', 'FlClash'"),
    );
  });

  test('Linux installs under the app binary and package names', () {
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(BINARY_NAME "$appName")'),
    );
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(APPLICATION_ID "$packageName")'),
    );
    expect(
      '"$appDisplayName"'
          .allMatches(_read('linux/runner/my_application.cc'))
          .length,
      2,
    );
    for (final format in ['deb', 'rpm', 'appimage']) {
      final config = _yaml('linux/packaging/$format/make_config.yaml');
      expect(config['display_name'], appDisplayName, reason: format);
      expect(config['generic_name'], appDisplayName, reason: format);
    }
    expect(
      _yaml('linux/packaging/deb/make_config.yaml')['package_name'],
      appName,
    );
    expect(
      _yaml('linux/packaging/rpm/make_config.yaml')['package_name'],
      isNull,
    );
  });

  test('Android installs and labels the launcher as the app', () {
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$appDisplayName</string>'),
    );
    expect(
      _read('android/app/build.gradle.kts'),
      contains('applicationId = "$packageName"'),
    );
  });

  test('Android packages and JNI callbacks keep the same identity', () {
    final nativeFiles = Directory('android')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) => const {
            '.kt',
            '.kts',
            '.pro',
            '.rs',
          }.contains(p.extension(file.path)),
        );
    for (final file in nativeFiles) {
      expect(file.path, isNot(contains('/com/follow/clash/')));
      expect(file.readAsStringSync(), isNot(contains('com.follow.clash')));
    }

    final glue = _read('android/core/jni/src/glue.rs');
    expect(glue, contains('$packageName.core.FrameReceiver'));
    expect(glue, contains('$packageName.core.PlatformHost'));
    expect(glue, contains('#[jni_mangle("$packageName.core.mobile.Mobile")]'));
    expect(glue, contains('pub extern "system" fn JNI_OnLoad'));

    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    for (final alias in [
      '.LauncherActivity',
      '.MainActivityAliasLight',
      '.MainActivityAliasDark',
    ]) {
      expect(manifest, contains('android:name="$alias"'));
      expect(manifest, contains('android:targetActivity=".MainActivity"'));
    }
    expect(
      _read(
        'android/app/src/main/kotlin/com/hi2shark/hi2nw/plugins/AppPlugin.kt',
      ),
      contains('"setLauncherIcon"'),
    );
  });
}
