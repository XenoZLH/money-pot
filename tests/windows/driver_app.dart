// This entrypoint adds UI automation to the normal Windows application.
import 'dart:io';

import 'package:flutter_driver/driver_extension.dart';
import 'package:money_pot/main.dart' as app;

void main() {
  if ((Platform.environment['MONEY_POT_DATA_DIR'] ?? '').isEmpty) {
    throw StateError(
      'Windows restart test requires an isolated ledger directory.',
    );
  }
  enableFlutterDriverExtension();
  app.main();
}
