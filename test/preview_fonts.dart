import 'dart:io';

import 'package:flutter/services.dart';

/// Registers host fonts for design snapshots: a CJK face as `Roboto`, the
/// Windows emoji font and the Material Icons shipped with the running SDK.
/// Missing files are skipped, so the snapshots fall back to the test font.
Future<void> loadPreviewFonts() async {
  await _loadFont('Roboto', const [
    'C:/Windows/Fonts/Alibaba_PuHuiTi.ttf',
    'C:/Windows/Fonts/simhei.ttf',
    'C:/Windows/Fonts/Deng.ttf',
  ]);
  await _loadFontFamily('DepartureMono', const [
    'assets/fonts/DepartureMono-Regular.otf',
  ]);
  await _loadFont('Segoe UI Emoji', const [
    'C:/Windows/Fonts/seguiemj.ttf',
  ]);
  final icons = materialIconsPath();
  if (icons != null) {
    await _loadFont('MaterialIcons', [icons]);
  }
}

/// Material Icons shipped with the Flutter SDK that runs this test.
String? materialIconsPath() {
  final exe = Platform.resolvedExecutable.replaceAll('\\', '/');
  const marker = '/bin/cache/';
  final index = exe.indexOf(marker);
  if (index < 0) return null;
  return '${exe.substring(0, index)}/bin/cache/artifacts/material_fonts/'
      'materialicons-regular.otf';
}

Future<void> _loadFont(String family, List<String> candidates) async {
  for (final path in candidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return;
  }
}

Future<void> _loadFontFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var added = false;
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    added = true;
  }
  if (added) {
    await loader.load();
  }
}
