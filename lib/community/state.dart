import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/repository.dart';
import '../impact/impact.dart';
import '../data/models.dart';
import '../data/post_intent.dart';
import '../data/preferences.dart';

final repositoryProvider = Provider<CommunityRepository>(
  (_) => throw StateError('Missing repository'),
);
final localStoreProvider = Provider<SharedPreferences>(
  (_) => throw StateError('Missing preferences'),
);
final communityProvider = AsyncNotifierProvider<CommunityController, Community>(
  CommunityController.new,
  retry: (_, _) => null,
);

class CommunityController extends AsyncNotifier<Community> {
  bool _busy = false;
  @override
  Future<Community> build() async {
    final data = await ref.watch(repositoryProvider).load();
    return Community.fromJson(data);
  }

  Future<void> refresh() => _update();
  Future<void> _update([String? operation, Json? params]) async {
    if (_busy) throw const CommunityError('gh_busy');
    _busy = true;
    final repo = ref.read(repositoryProvider);
    try {
      if (operation != null) {
        await repo.mutate(operation, params!);
      }
      if (!ref.mounted) return;
      // After a successful write, never ask the user to resubmit because
      // refreshing failed. Reload the feed from an explicit retry screen.
      try {
        final next = Community.fromJson(await repo.load());
        if (ref.mounted) state = AsyncData(next);
      } catch (e, s) {
        if (ref.mounted) state = AsyncError(e, s);
      }
    } on CommunityError catch (e, s) {
      if (ref.mounted &&
          ['gh_suspended', 'gh_phone', 'gh_corrupt'].contains(e.code)) {
        state = AsyncError(e, s);
      }
      rethrow;
    } finally {
      _busy = false;
    }
  }

  Future<void> join(int avatar, String birth) => _update('gh_join', {
    'p_alias': aliases[avatar],
    'p_avatar': avatar,
    'p_birth': birth,
  });
  Future<void> publish(
    String topic,
    String kind,
    String body, {
    String? parent,
    String? replyTo,
    PostIntent? intent,
    bool illustrated = false,
  }) async {
    late final demo = ref.read(repositoryProvider).demo;
    if (illustrated && (!demo || parent != null || kind == 'reply')) {
      throw const CommunityError('gh_invalid');
    }
    // Do not silently post an unaddressed message to a connected community.
    if (replyTo != null && !demo) throw const CommunityError('gh_forbidden');
    await _update('gh_publish', {
      'p_topic': topic,
      'p_kind': kind,
      'p_body': body.trim(),
      'p_parent': parent,
      if (replyTo != null) 'p_reply_to': replyTo,
      if (illustrated) 'p_illustrated': true,
      if (intent != null && demo && postIntentsEnabled) 'p_intent': intent.name,
    });
  }

  Future<void> withdraw(Entry entry) async {
    final board = state.asData?.value;
    if (!ref.read(repositoryProvider).demo ||
        board?.me?.id != entry.authorId ||
        !identical(board?.entries[entry.id], entry)) {
      throw const CommunityError('gh_forbidden');
    }
    await _update('gh_withdraw_local', {'p_post': entry.id});
  }

  Future<void> answerScenario(String dayId, String optionId, String note) =>
      _update('gh_answer_scenario', {
        'p_day': dayId,
        'p_option': optionId,
        'p_note': note,
      });
  Future<void> setImpact(ContentRef target, ImpactKind? kind) =>
      _update('gh_set_impact', {'p_target': target.key, 'p_kind': kind?.name});
  Future<void> reportScenario(String answerId, String reason) =>
      _update('gh_report_scenario', {'p_answer': answerId, 'p_reason': reason});
  Future<void> setDiscovery(bool value) =>
      _update('gh_discovery', {'p_enabled': value});
  Future<void> block(String id, bool value) =>
      _update('gh_block', {'p_member': id, 'p_blocked': value});
  Future<void> report(String id, String reason) =>
      _update('gh_report', {'p_post': id, 'p_reason': reason});
  Future<void> review(String id, String action) =>
      _update('gh_review', {'p_report': id, 'p_action': action});
}

// Keep the pre-existing offline demo key. Connected environments always
// override this prefix with their own installation and project identity.
final memberStoragePrefixProvider = Provider<String>((_) => 'ghareeb');
final savedProvider = NotifierProvider<SavedItems, Set<String>>(SavedItems.new);

class SavedItems extends Notifier<Set<String>> {
  String? _key;
  Future<void> _pending = Future.value();

  // The key can be reused after a sign out. Old controls and queued writes
  // must never apply to a fresh sign-in, even under the same account.
  late Object _session;
  Object get session => _session;

  @override
  Set<String> build() {
    ref.watch(repositoryProvider);
    _session = Object();
    ref.onDispose(() => _session = Object());
    final id = ref.watch(communityProvider.select((v) => v.value?.me?.id));
    final prefix = ref.watch(memberStoragePrefixProvider);
    _key = id == null ? null : '$prefix.saved.$id';
    if (_key == null) return const {};
    final stored = ref.watch(localStoreProvider).get(_key!);
    return stored is List<Object?>
        ? Set.unmodifiable(stored.whereType<String>())
        : const {};
  }

  // A rapid double tap must toggle twice even if the first write is pending.
  Future<void> toggle(String id) => _enqueue(id, null);

  /// Setting the intended value makes repeated taps and undo idempotent.
  Future<void> setSaved(String id, bool value) => _enqueue(id, value);

  Future<void> _enqueue(String id, bool? value) {
    final origin = _session;
    final key = _key;
    if (key == null) throw const CommunityError('gh_forbidden');
    final write = _pending.then((_) async {
      if (!ref.mounted || _session != origin) return;
      final root = ref.read(communityProvider).asData?.value.entries[id];
      if (root == null || root.parent != null) return;
      final wasSaved = state.contains(id);
      if (_session != origin || value == wasSaved) return;
      final next = Set.of(state);
      if (wasSaved) {
        next.remove(id);
      } else {
        next.add(id);
      }
      final store = ref.read(localStoreProvider);
      await persistPreference(
        store,
        () => store.setStringList(key, next.toList()),
      );
      if (ref.mounted && _session == origin) state = Set.unmodifiable(next);
    });
    _pending = write.catchError((Object _) {});
    return write;
  }
}
