import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate_app_icons.dart';

void main() {
  test('the dark plate draws the plate layer of app.svg as it stands', () {
    final source = File('assets_source/images/icon/app.svg').readAsStringSync();
    const cool = 'fill="url(#cool)"';
    final edited = source.replaceFirst(cool, '$cool opacity="0.5"');
    expect(edited, isNot(source));

    final svg = darkPlateDocument(edited, 1024);

    final layer = RegExp(r'<g id="plate-fill">[\s\S]*?</g>');
    expect(layer.firstMatch(svg)![0], layer.firstMatch(edited)![0]);
    expect(svg, endsWith('</defs><use xlink:href="#plate-fill"/></svg>'));
    expect(svg, contains('stop-color="#4a5684"'));
    expect(svg, isNot(contains('#edf2ff')));
    String? opacityOf(String id, String offset) {
      final gradient = RegExp(
        '<radialGradient id="$id"[\\s\\S]*?</radialGradient>',
      ).firstMatch(svg)![0]!;
      return RegExp(
        '<stop offset="${RegExp.escape(offset)}" [^>]*stop-opacity="([^"]+)"',
      ).firstMatch(gradient)?[1];
    }

    expect(opacityOf('warm', '0'), '0.2');
    expect(opacityOf('warm', '0.45'), '0.13');
    expect(opacityOf('cool', '0'), '0.15');
    expect(opacityOf('cool', '0.45'), '0.1');
  });

  test('the dark art changes only the shadow and lights of app.svg', () {
    final source = File('assets_source/images/icon/app.svg').readAsStringSync();

    final svg = darkArtDocument(source, 1024);

    for (final light in [
      'fill="#38bdf8" transform="translate(0 19.72)" filter="url(#glow)" opacity="0.28"',
      'fill="#0b1224" transform="translate(0 4.28)" filter="url(#drop)" opacity="0.7"',
      'fill="#ffffff" mask="url(#innerlight)" opacity="0.15"',
      'fill="#ffc2ae" mask="url(#toplight)" opacity="0.28"',
    ]) {
      expect(svg, contains(light));
    }
    final body = RegExp(r'<g id="body">[\s\S]*?\n    </g>');
    expect(body.firstMatch(svg)![0], body.firstMatch(source)![0]);
    expect(
      () => darkArtDocument(source.replaceFirst('#60a5fa', '#60a4fa'), 1024),
      throwsStateError,
    );
  });

  test('Dart app icons flatten the plate and art from app.svg', () {
    final source = File('assets_source/images/icon/app.svg').readAsStringSync();

    final light = appIconDocument(source, 1024);
    expect(light, contains('<use xlink:href="#plate-fill"'));
    expect(light, contains('<use xlink:href="#art"'));
    expect(light, contains('stop-color="#fffefd"'));
    expect(light, contains('fill="#7dd3fc"'));

    final dark = appIconDocument(source, 1024, dark: true);
    expect(dark, contains('<use xlink:href="#plate-fill"'));
    expect(dark, contains('<use xlink:href="#art"'));
    expect(dark, contains('stop-color="#34303a"'));
    expect(dark, contains('fill="#38bdf8"'));
    expect(dark, isNot(contains('stop-color="#fffefd"')));

    for (final name in ['icon.png', 'icon_light.png', 'icon_dark.png']) {
      expect(File('assets/images/$name').existsSync(), isTrue, reason: name);
    }
  });

  test('the macOS icon swaps both layers under the dark icon style', () {
    const icon = 'macos/Runner/AppIcon.icon';
    final document =
        jsonDecode(File('$icon/icon.json').readAsStringSync())
            as Map<String, dynamic>;
    final layers = {
      for (final group in document['groups'] as List)
        for (final layer in (group as Map)['layers'] as List)
          (layer as Map)['name']: layer,
    };

    expect(layers.keys, ['art', 'plate']);
    for (final name in ['art', 'plate']) {
      expect(layers[name], isNot(contains('image-name')));
      expect(layers[name]!['image-name-specializations'], [
        {'value': '$name.png'},
        {'appearance': 'dark', 'value': '${name}_dark.png'},
      ]);
    }
    for (final name in [
      'art.png',
      'art_dark.png',
      'plate.png',
      'plate_dark.png',
    ]) {
      expect(File('$icon/Assets/$name').existsSync(), isTrue, reason: name);
    }
  });
}
