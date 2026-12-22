import 'dart:io';

import 'package:flutter/services.dart';

Future<void> loadSdkFonts({bool includeWeightVariants = false}) async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  // The VM test executable is under artifacts/engine/<platform>/.
  final directory = flutterRoot == null
      ? File(Platform.resolvedExecutable).uri.resolve('../../material_fonts/')
      : Directory('$flutterRoot/bin/cache/artifacts/material_fonts').uri;
  final roboto = FontLoader('Roboto');
  for (final name in [
    'roboto-regular.ttf',
    if (includeWeightVariants) ...['roboto-medium.ttf', 'roboto-bold.ttf'],
  ]) {
    roboto.addFont(
      File.fromUri(
        directory.resolve(name),
      ).readAsBytes().then(ByteData.sublistView),
    );
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File.fromUri(
        directory.resolve('materialicons-regular.otf'),
      ).readAsBytes().then(ByteData.sublistView),
    );
  await icons.load();
}
