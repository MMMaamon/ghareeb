import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/preferences.dart';
import '../data/repository.dart';
import '../l10n/language.dart';
import '../privacy/session_mode.dart';

final readingLanguageProvider = NotifierProvider<ReadingLanguage, AppLanguage?>(
  ReadingLanguage.new,
);

/// Null leaves the feed unchanged. Only the language code is saved for the
/// current member. A guest's choice belongs to this provider instance alone.
class ReadingLanguage extends Notifier<AppLanguage?> {
  String? _key;
  Object? _session;
  Object? _saving;

  Object? get session => _session;

  @override
  AppLanguage? build() {
    ref.watch(repositoryProvider);
    final member = ref.watch(
      communityProvider.select((board) => board.asData?.value.me?.id),
    );
    _session = member == null ? null : Object();
    ref.onDispose(() => _session = null);
    _key = null;
    if (member == null || ref.watch(temporarySessionProvider)) return null;
    final prefix = ref.watch(memberStoragePrefixProvider);
    final key = _key = '$prefix.readingLanguage.$member';
    return AppLanguage.parse(ref.watch(localStoreProvider).get(key));
  }

  Future<void> change(AppLanguage? value) async {
    final current = _session;
    if (current == null) throw const CommunityError('gh_forbidden');
    if (_saving == current) throw const CommunityError('gh_busy');
    if (value == state) return;
    final key = _key;
    if (key == null) {
      state = value;
      return;
    }
    final store = ref.read(localStoreProvider);
    _saving = current;
    try {
      await persistPreference(
        store,
        () => value == null
            ? store.remove(key)
            : store.setString(key, value.code),
      );
      if (ref.mounted && current == _session) state = value;
    } finally {
      if (_saving == current) _saving = null;
    }
  }
}
