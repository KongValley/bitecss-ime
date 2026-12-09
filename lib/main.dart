import 'package:flutter/material.dart';

import 'app/companion_app.dart';
import 'ime/ui/ime_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CompanionApp());
}

@pragma('vm:entry-point')
void imeMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ImeKeyboardApp());
}
