import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ambient screen backgrounds are bundled and decode', () async {
    for (final path in [
      'assets/backgrounds/listen.png',
      'assets/backgrounds/library.png',
      'assets/backgrounds/saved.png',
    ]) {
      final bytes = (await rootBundle.load(path)).buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();

      expect(frame.image.width, greaterThan(0), reason: path);
      expect(frame.image.height, greaterThan(0), reason: path);

      frame.image.dispose();
      codec.dispose();
    }
  });
}
