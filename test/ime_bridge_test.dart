import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'editor changes replace the token and native rejections reach Dart',
    () async {
      const channel = MethodChannel('ime/session-test');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final bridge = MethodChannelImeBridge(channel: channel);
      final received = <int?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final arguments = call.arguments as Map<Object?, Object?>;
        received.add(arguments['sessionId'] as int?);
        return arguments['sessionId'] == 17;
      });
      addTearDown(() {
        channel.setMethodCallHandler(null);
        messenger.setMockMethodCallHandler(channel, null);
      });
      Future<void> send(String method, int? sessionId) async {
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(
              method,
              sessionId == null ? null : {'sessionId': sessionId},
            ),
          ),
          (_) {},
        );
      }

      await send('onStartInput', 16);
      expect(await bridge.commitText('a'), isFalse);
      await send('onStartInputView', 17);
      expect(await bridge.commitText('你好'), isTrue);
      await bridge.setComposingText('ma');
      await bridge.recordRecentEmoji('😀');
      await send('onFinishInputView', null);
      expect(await bridge.commitText('b'), isFalse);
      expect(received, [16, 17, 17, 17, null]);
    },
  );
}
