import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's real font. The stand-in test font runs much wider, so
/// layout checks near a size limit would fail where no phone does.
Future<void> loadMontserrat() async {
  final font = FontLoader('Montserrat');
  for (final file in Directory('assets/fonts').listSync()) {
    if (file is! File || !file.path.contains('Montserrat')) continue;
    final bytes = file.readAsBytesSync();
    font.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await font.load();
}
