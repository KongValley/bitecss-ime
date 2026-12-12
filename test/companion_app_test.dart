import 'package:android_ime_flutter/app/companion_app.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_companion_bridge.dart';

void main() {
  Future<FakeCompanionBridge> pumpApp(
    WidgetTester tester, {
    FakeCompanionBridge? bridge,
    ThemeMode themeMode = ThemeMode.light,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size * 2.0;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final fake = bridge ?? FakeCompanionBridge();
    // A fresh key rebuilds the page state, so every pump reloads the bridge.
    await tester.pumpWidget(
      CompanionApp(
        key: UniqueKey(),
        bridge: fake,
        themeMode: themeMode,
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  /// Scrolls the page until [finder] is on screen. The page is a lazy
  /// [ListView], so sections below the fold do not exist until scrolled to.
  Future<Finder> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    return finder;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = await reveal(tester, find.byKey(ValueKey(key)));
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  bool isSelected(WidgetTester tester, String key) {
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Semantics),
          )
          .first,
    );
    return semantics.properties.selected ?? false;
  }

  testWidgets('layout choice is saved and shown as selected', (tester) async {
    final bridge = await pumpApp(tester);
    expect(bridge.savedSettings, isEmpty);
    expect(isSelected(tester, 'layout_qwerty'), isTrue);

    await tapKey(tester, 'layout_nineKey');

    expect(bridge.savedSettings.single.layoutMode, ImeLayoutMode.nineKey);
    expect(bridge.settings.layoutMode, ImeLayoutMode.nineKey);
    expect(isSelected(tester, 'layout_nineKey'), isTrue);
    expect(isSelected(tester, 'layout_qwerty'), isFalse);

    await tapKey(tester, 'layout_qwerty');

    expect(bridge.savedSettings.last.layoutMode, ImeLayoutMode.qwerty);
    expect(isSelected(tester, 'layout_qwerty'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('segmented controls and switches persist', (tester) async {
    final bridge = await pumpApp(tester);

    await tapKey(tester, 'skin_pixel');
    expect(bridge.savedSettings.last.skin, ImeSkin.pixel);
    expect(isSelected(tester, 'skin_pixel'), isTrue);
    expect(isSelected(tester, 'skin_classic'), isFalse);

    await tapKey(tester, 'seg_height_tall');
    expect(bridge.savedSettings.last.heightMode, ImeHeightMode.tall);
    expect(isSelected(tester, 'seg_height_tall'), isTrue);

    await tapKey(tester, 'seg_hand_left');
    expect(bridge.savedSettings.last.handMode, ImeHandMode.left);
    await tapKey(tester, 'switch_number_row');
    expect(bridge.savedSettings.last.numberRow, isTrue);

    await tapKey(tester, 'seg_theme_dark');
    expect(bridge.savedSettings.last.themeMode, ImeThemeMode.dark);

    await tapKey(tester, 'seg_language_en');
    expect(bridge.savedSettings.last.defaultLanguage, ImeLanguage.en);

    await tapKey(tester, 'switch_hide_composing');
    expect(bridge.savedSettings.last.hideComposingText, isFalse);

    await tapKey(tester, 'switch_secure_window');
    expect(bridge.savedSettings.last.secureWindowEnabled, isFalse);

    await tapKey(tester, 'switch_block_accessibility');
    expect(bridge.savedSettings.last.blockAccessibilityScrape, isFalse);

    await tapKey(tester, 'switch_incognito');
    expect(bridge.savedSettings.last.incognitoMode, isTrue);

    await tapKey(tester, 'switch_typing_memory');
    expect(bridge.savedSettings.last.typingMemoryEnabled, isFalse);

    await tapKey(tester, 'seg_haptic_strong');
    expect(bridge.savedSettings.last.hapticStrength, ImeHapticStrength.strong);
    expect(bridge.feedback, contains(ImeFeedbackType.standard));

    await tapKey(tester, 'switch_sound');
    expect(bridge.savedSettings.last.soundEnabled, isFalse);

    await tapKey(tester, 'switch_preview');
    expect(bridge.savedSettings.last.keyPreviewEnabled, isFalse);

    await tapKey(tester, 'switch_clipboard');
    expect(bridge.savedSettings.last.clipboardEnabled, isFalse);

    await tapKey(tester, 'switch_expire_clipboard');
    expect(bridge.savedSettings.last.expireClipboard, isTrue);
    await tapKey(tester, 'switch_bottom_clipboard_bar');
    expect(bridge.savedSettings.last.bottomClipboardBarEnabled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('haptic strength is hidden while haptics are off',
      (tester) async {
    final bridge = await pumpApp(tester);
    await reveal(tester, find.byKey(const ValueKey('seg_haptic_medium')));

    await tapKey(tester, 'switch_haptic');

    expect(bridge.savedSettings.last.hapticEnabled, isFalse);
    expect(find.byKey(const ValueKey('seg_haptic_medium')), findsNothing);
  });

  testWidgets('storage failures allow retry and preserve unsaved phrases',
      (tester) async {
    final bridge = await pumpApp(
      tester,
      bridge: FakeCompanionBridge()..storageUnavailable = true,
    );
    await reveal(tester, find.text('无法读取打字记忆，点按重试'));
    final retry = await reveal(tester, find.text('无法读取剪贴板和常用语，点按重试'));
    bridge.storageUnavailable = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('好的，收到！'), findsOneWidget);
    final input = await reveal(tester, find.descendant(
      of: find.byKey(const ValueKey('section_clipboard')),
      matching: find.byType(TextField),
    ));
    await tester.enterText(input, '需要保存的常用语');
    final button = await reveal(tester, find.widgetWithText(FilledButton, '添加'));
    bridge.storageUnavailable = true;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('本地数据暂时不可用，请稍后重试'), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, '需要保存的常用语');
    expect(bridge.addedPhrases, isEmpty);
  });

  testWidgets('phrases and clipboard history are managed in tabs',
      (tester) async {
    final bridge = await pumpApp(tester);
    await reveal(tester, find.text('好的，收到！'));
    expect(find.text('好的，收到！'), findsOneWidget);
    expect(find.text('目前请假同学：刘念、叶克'), findsNothing);

    await tapKey(tester, 'seg_clip_history');
    expect(find.text('目前请假同学：刘念、叶克'), findsOneWidget);
    expect(find.text('好的，收到！'), findsNothing);

    await tapKey(tester, 'clip_delete_c2');
    expect(bridge.deletedClips, ['c2']);
    expect(find.text('目前请假同学：刘念、叶克'), findsNothing);

    await tapKey(tester, 'seg_clip_phrases');
    await tapKey(tester, 'phrase_pin_p1');
    expect(bridge.pinnedPhrases, ['p1']);

    await tapKey(tester, 'phrase_delete_p2');
    expect(bridge.deletedPhrases, ['p2']);
    expect(find.text('麻烦稍等，我确认一下'), findsNothing);

    final input = await reveal(
      tester,
      find.descendant(
        of: find.byKey(const ValueKey('section_clipboard')),
        matching: find.byType(TextField),
      ),
    );
    await tester.enterText(input, '会议室在 3 楼');
    await tester.pumpAndSettle();
    final addButton = await reveal(
      tester,
      find.widgetWithText(FilledButton, '添加'),
    );
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(bridge.addedPhrases, ['会议室在 3 楼']);
    expect(find.text('会议室在 3 楼'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup guide stays until the keyboard is enabled and selected',
      (tester) async {
    final bridge = await pumpApp(
      tester,
      bridge: FakeCompanionBridge(
        status: const ImeStatus(isEnabled: true),
      ),
    );
    expect(find.text('待启用'), findsOneWidget);
    expect(find.text('切换为当前系统默认输入法'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '系统设置'));
    await tester.pumpAndSettle();
    expect(bridge.openedImeSettings, 1);

    await tester.tap(find.widgetWithText(FilledButton, '选择输入法'));
    await tester.pumpAndSettle();
    expect(bridge.pickerShown, 1);
  });

  testWidgets('picker is disabled until the keyboard is enabled',
      (tester) async {
    await pumpApp(
      tester,
      bridge: FakeCompanionBridge(status: const ImeStatus()),
    );
    final pickerButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '选择输入法'),
    );
    expect(pickerButton.onPressed, isNull);
  });

  testWidgets('settings changed on the keyboard are reloaded on resume',
      (tester) async {
    final bridge = await pumpApp(tester);
    bridge.settings = const ImeSettings(layoutMode: ImeLayoutMode.nineKey);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('layout_nineKey')));

    expect(bridge.savedSettings, isEmpty);
    expect(isSelected(tester, 'layout_nineKey'), isTrue);
  });

  testWidgets('settings changed on the keyboard update the page at once',
      (tester) async {
    final bridge = await pumpApp(tester);
    expect(isSelected(tester, 'layout_qwerty'), isTrue);

    bridge.emitSettings(
      const ImeSettings(
        layoutMode: ImeLayoutMode.nineKey,
        skin: ImeSkin.pixel,
      ),
    );
    await tester.pumpAndSettle();

    expect(isSelected(tester, 'layout_nineKey'), isTrue);
    expect(isSelected(tester, 'layout_qwerty'), isFalse);
    await reveal(tester, find.byKey(const ValueKey('skin_pixel')));
    expect(isSelected(tester, 'skin_pixel'), isTrue);
    // The page only mirrors the change; it must not save it back.
    expect(bridge.savedSettings, isEmpty);
  });

  testWidgets('method channel forwards onSettingsChanged to the handler',
      (tester) async {
    const channel = MethodChannel('android_ime_flutter/app_test');
    final bridge = MethodChannelCompanionAppBridge(channel: channel);
    ImeSettings? received;
    bridge.setSettingsChangedHandler((next) => received = next);

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      'android_ime_flutter/app_test',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onSettingsChanged', {'layoutMode': 'nineKey'}),
      ),
      (ByteData? data) {},
    );

    expect(received?.layoutMode, ImeLayoutMode.nineKey);

    bridge.setSettingsChangedHandler(null);
  });

  testWidgets('typing memory section filters, deletes, clears, and reacts to live updates',
      (tester) async {
    final bridge = await pumpApp(tester);
    await reveal(tester, find.byKey(const ValueKey('section_typing_memory')));

    expect(find.text('王小明'), findsOneWidget);
    expect(find.text('奉化'), findsOneWidget);

    // Filter to user phrases only -> built-in `奉化` hidden, `王小明` & `库洛` shown.
    await tapKey(tester, 'seg_memory_phrases');
    expect(find.text('王小明'), findsOneWidget);
    expect(find.text('库洛'), findsOneWidget);
    expect(find.text('奉化'), findsNothing);

    // Delete individual learned phrase.
    await tapKey(tester, "memory_delete_ku'luo|库洛");
    expect(bridge.deletedMemoryIds, ["ku'luo|库洛"]);
    expect(find.text('库洛'), findsNothing);

    // Live update from IME immediately renders newly learned word.
    bridge.emitTypingMemory(
      const TypingMemorySnapshot(
        entries: [
          TypingMemoryEntry(
            pinyinKey: "xin'ci",
            text: '新词',
            count: 2,
            lastUsed: 9000,
            isUserPhrase: true,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('新词'), findsOneWidget);

    // Clear all memory.
    await tapKey(tester, 'memory_clear_all');
    expect(bridge.clearedTypingMemory, 1);
    expect(find.text('新词'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('method channel forwards onTypingMemoryUpdated to the handler',
      (tester) async {
    const channel = MethodChannel('android_ime_flutter/app_memory_test');
    final bridge = MethodChannelCompanionAppBridge(channel: channel);
    TypingMemorySnapshot? received;
    bridge.setTypingMemoryUpdatedHandler((next) => received = next);

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      'android_ime_flutter/app_memory_test',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onTypingMemoryUpdated', {
          'entries': [
            {
              'pinyinKey': "ni'hao",
              'text': '你好',
              'count': 4,
              'lastUsed': 1234,
              'isUserPhrase': false,
            },
          ],
          'bigrams': [],
          'recentEmojis': ['🔥'],
        }),
      ),
      (ByteData? data) {},
    );

    expect(received?.entries.single.text, '你好');
    expect(received?.recentEmojis, ['🔥']);

    bridge.setTypingMemoryUpdatedHandler(null);
  });

  testWidgets('fits a 320dp-wide screen in every theme', (tester) async {
    for (final themeMode in ThemeMode.values) {
      await pumpApp(
        tester,
        size: const Size(320, 640),
        themeMode: themeMode,
      );
      for (final section in const [
        'section_status',
        'section_layout',
        'section_appearance',
        'section_privacy_guard',
        'section_typing_memory',
        'section_feedback',
        'section_clipboard',
        'section_sandbox',
      ]) {
        await reveal(tester, find.byKey(ValueKey(section)));
        expect(
          tester.takeException(),
          isNull,
          reason: '$themeMode theme overflowed at $section',
        );
      }
    }
  });
}
