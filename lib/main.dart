import 'package:flutter/widgets.dart';

import 'l10n/detection.dart';
import 'mobile/bootstrap.dart';
import 'mobile/render_mode.dart';

Future<void> main() async {
  prepareRendering();
  final app = startMobile();
  await prepareLanguage();
  runApp(await app);
}
