import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A web renderer override never changes account mode or persistence.
bool get liteMode => kIsWeb && Uri.base.queryParameters['lite'] == '1';

void prepareRendering() {
  WidgetsFlutterBinding.ensureInitialized();
  final cache = PaintingBinding.instance.imageCache;
  cache.maximumSize = liteMode ? 48 : 180;
  cache.maximumSizeBytes = (liteMode ? 12 : 48) * 1024 * 1024;
}
