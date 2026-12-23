import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/preferences.dart';
import '../data/repository.dart';
import 'detection.dart';
import 'language.dart';

final languageProvider = NotifierProvider<LanguageController, AppLanguage?>(
  LanguageController.new,
);
final effectiveLanguageProvider = Provider<AppLanguage>(
  (ref) => ref.watch(languageProvider) ?? automaticLanguage,
);

/// Null means automatic. TrialStore is memory-only and shares no preferences
/// with a signed-in user. A failed write never changes the active language.
class LanguageController extends Notifier<AppLanguage?> {
  static const key = 'ghareeb.language.v1';
  bool _saving = false;

  @override
  AppLanguage? build() =>
      AppLanguage.parse(ref.watch(localStoreProvider).get(key));

  Future<void> select(AppLanguage? language) async {
    if (state == language) return;
    if (_saving) throw const CommunityError('gh_busy');
    final store = ref.read(localStoreProvider);
    _saving = true;
    try {
      await persistPreference(
        store,
        () => language == null
            ? store.remove(key)
            : store.setString(key, language.code),
      );
      if (ref.mounted && identical(store, ref.read(localStoreProvider))) {
        state = language;
      }
    } finally {
      _saving = false;
    }
  }
}
