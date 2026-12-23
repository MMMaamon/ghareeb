import 'package:flutter/widgets.dart';

import 'l10n/detection.dart';
import 'mobile/render_mode.dart';
import 'privacy/guest_session.dart';
import 'live/network.dart' show LocalPlayground;

/// Standalone, temporary playground. Never opens the hosted member session.
Future<void> main() async {
  prepareRendering();
  await prepareLanguage();
  runApp(const GuestSession(child: LocalPlayground(temporary: true)));
}
