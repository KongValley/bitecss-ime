import 'dart:io';
import 'dart:ui' as ui;

import 'package:android_ime_flutter/app/companion_app.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_companion_bridge.dart';
import 'preview_fonts.dart';

/// Design snapshot harness for the settings app: renders each screen and,
/// when `IME_PREVIEW=1` is set, writes PNG files to `build/preview/`.
///
///   cmd /c "set IME_PREVIEW=1&& flutter test test/companion_preview_test.dart"
///
/// Without the variable the test only checks that every screen renders
/// without layout overflow.
void main() {
  final capture = Platform.environment['IME_PREVIEW'] == '1';

  setUpAll(() async {
    if (capture) {
      await loadPreviewFonts();
    }
  });

  Future<FakeCompanionBridge> pumpApp(
    WidgetTester tester, {
    required GlobalKey boundaryKey,
    bool dark = false,
    bool ready = true,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size * 2.0;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final bridge = FakeCompanionBridge(
      status: ready
          ? const ImeStatus(isEnabled: true, isSelected: true)
          : const ImeStatus(isEnabled: true),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: CompanionApp(
          // A fresh key rebuilds the page state, so every pump reloads data.
          key: UniqueKey(),
          bridge: bridge,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return bridge;
  }

  Future<void> snap(
    WidgetTester tester,
    GlobalKey boundaryKey,
    String name,
  ) async {
    expect(tester.takeException(), isNull);
    if (!capture) return;
    final boundary = boundaryKey.currentContext!.findRenderObject()
        as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/preview/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }

  /// Scrolls the lazy page until [finder] is on screen, then snaps.
  Future<void> snapAt(
    WidgetTester tester,
    GlobalKey boundaryKey,
    Finder finder,
    String name,
  ) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await snap(tester, boundaryKey, name);
  }

  testWidgets('setup guide and home', (tester) async {
    final key = GlobalKey();
    await pumpApp(tester, boundaryKey: key, ready: false);
    await snap(tester, key, 'app_01_setup_light');

    await pumpApp(tester, boundaryKey: key);
    await snap(tester, key, 'app_02_home_light');
  });

  testWidgets('sections in the light theme', (tester) async {
    final key = GlobalKey();
    await pumpApp(tester, boundaryKey: key);

    final nineKey = find.byKey(const ValueKey('layout_nineKey'));
    await tester.ensureVisible(nineKey);
    await tester.tap(nineKey);
    await tester.pumpAndSettle();

    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_layout')),
      'app_03_layout_light',
    );
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_appearance')),
      'app_04_appearance_light',
    );
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_feedback')),
      'app_05_feedback_light',
    );
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_clipboard')),
      'app_06_phrases_light',
    );

    final history = find.byKey(const ValueKey('seg_clip_history'));
    await tester.ensureVisible(history);
    await tester.tap(history);
    await tester.pumpAndSettle();
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_clipboard')),
      'app_07_history_light',
    );

    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_sandbox')),
      'app_08_sandbox_light',
    );
  });

  testWidgets('sections in the dark theme', (tester) async {
    final key = GlobalKey();
    await pumpApp(tester, boundaryKey: key, dark: true);
    await snap(tester, key, 'app_09_home_dark');
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_layout')),
      'app_10_layout_dark',
    );
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_feedback')),
      'app_11_feedback_dark',
    );
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_clipboard')),
      'app_12_phrases_dark',
    );
  });

  testWidgets('narrow screen', (tester) async {
    final key = GlobalKey();
    await pumpApp(tester, boundaryKey: key, size: const Size(320, 640));
    await snap(tester, key, 'app_13_narrow320_home_light');
    await snapAt(
      tester,
      key,
      find.byKey(const ValueKey('section_layout')),
      'app_14_narrow320_layout_light',
    );
  });
}
