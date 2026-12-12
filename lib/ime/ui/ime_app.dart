import 'dart:async';

import 'package:flutter/material.dart';

import '../bridge/ime_bridge.dart';
import '../controller/ime_controller.dart';
import 'keyboard_shell.dart';

class ImeKeyboardApp extends StatefulWidget {
  const ImeKeyboardApp({
    super.key,
    this.bridge,
  });

  final ImeBridge? bridge;

  @override
  State<ImeKeyboardApp> createState() => _ImeKeyboardAppState();
}

class _ImeKeyboardAppState extends State<ImeKeyboardApp> {
  late final ImeController _controller;
  final _themeMode = ValueNotifier(ThemeMode.light);

  void _syncTheme() {
    _themeMode.value = _controller.isDarkTheme ? ThemeMode.dark : ThemeMode.light;
  }

  @override
  void initState() {
    super.initState();
    _controller = ImeController(
      bridge: widget.bridge ?? MethodChannelImeBridge(),
    );
    _controller.addListener(_syncTheme);
    unawaited(_controller.initialize());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.warmUpPinyinDictionary());
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_syncTheme);
    _themeMode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorSchemeSeed: const Color(0xFF1F6FEB),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFF6FA3FF),
          ),
          themeMode: mode,
          home: Builder(
            builder: (context) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                // The keyboard has fixed-height rows; cap the system font scale so
                // a very large accessibility setting cannot overflow a key slot.
                data: media.copyWith(
                  textScaler: media.textScaler.clamp(maxScaleFactor: 1.15),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: KeyboardShell(controller: _controller),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
