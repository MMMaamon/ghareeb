part of 'demo.dart';

/// Keep v1 unchanged. A single serialized v2 is the commit point. A damaged
/// committed version must never lead to a silent rollback or a fresh join.
final class _DemoStorage {
  const _DemoStorage(this.store);
  final SharedPreferences store;
  static const damaged = 'ghareeb.demo.damaged';
  static const legacy = 'ghareeb.demo.v1';
  static const current = 'ghareeb.demo.v2';
  static const previous = 'ghareeb.demo.v2.previous';

  _Board _decode(Object? raw, {bool v1 = false}) {
    try {
      final data = jsonDecode(raw as String) as Json;
      if (!v1 && data['version'] != 2) throw const FormatException();
      final board = _Board.fromJson(data, legacy: v1);
      board.validate();
      return board;
    } catch (_) {
      throw const CommunityError('gh_corrupt');
    }
  }

  Future<_Board?> open() async {
    final active = store.get(current);
    if (active != null) return _decode(active);
    if (store.get(previous) != null) throw const CommunityError('gh_corrupt');
    final original = store.get(legacy);
    if (original == null) return null;
    final board = _decode(original, v1: true);
    await commit(board);
    return board;
  }

  Future<void> _write(String key, String raw) async {
    await persistPreference(store, () => store.setString(key, raw));
    // SharedPreferences has an optimistic RAM cache. Verify the platform
    // value, not the cache, before exposing a successful migration.
    try {
      await store.reload();
      if (store.get(key) != raw) throw const CommunityError('gh_store');
    } catch (_) {
      throw const CommunityError('gh_store');
    }
  }

  Future<void> commit(_Board board, {bool recovery = false}) async {
    final next = jsonEncode(board.toJson());
    _decode(next);
    final active = store.get(current);
    if (active == next) return;
    if (!recovery && active is String) {
      _decode(active);
      await _write(previous, active);
    }
    await _write(current, next);
    _decode(store.get(current));
  }

  _Board? get backup {
    for (final key in [previous, legacy]) {
      final raw = store.get(key);
      if (raw == null) continue;
      try {
        return _decode(raw, v1: key == legacy);
      } on CommunityError {
        continue;
      }
    }
    return null;
  }

  Future<void> restore() async {
    await store.reload();
    final original = store.get(current);
    if (original != null) {
      try {
        _decode(original);
        return; // Another retry already repaired it.
      } on CommunityError {
        // Continue only after explicit confirmation in the recovery UI.
      }
    }
    final saved = backup;
    if (saved == null) throw const CommunityError('gh_corrupt');
    // Consent may have been withdrawn in the newer snapshot.
    saved.discoverable = false;
    if (original != null) {
      await _write(damaged, jsonEncode(original));
    }
    await commit(saved, recovery: true);
  }
}

extension _Integrity on _Board {
  void validate() {
    void require(bool valid) {
      if (!valid) throw const FormatException('Invalid local board');
    }

    final ids = <String>{};
    require(me['id'] == _Board._meId);
    for (final row in [me, ...members]) {
      final person = Member.fromJson(row);
      require(person.id.isNotEmpty && ids.add(person.id));
      require(
        person.avatar >= 0 &&
            person.avatar < aliases.length &&
            person.name.trim().isNotEmpty,
      );
    }
    require(blocked.toSet().length == blocked.length);
    require(!blocked.contains(_Board._meId) && ids.containsAll(blocked));
    final roots = <String>{};
    final replyRoots = <String, String>{};
    final all = <String>{};
    for (final row in posts) {
      final entry = Entry.fromJson(row);
      require(
        entry.id.isNotEmpty &&
            all.add(entry.id) &&
            ids.contains(entry.authorId),
      );
      require(entry.body.isNotEmpty);
      if (entry.parent == null) {
        require(entry.kind == 'ask' || entry.kind == 'story');
        roots.add(entry.id);
      } else {
        require(entry.kind == 'reply');
        replyRoots[entry.id] = entry.parent!;
      }
    }
    for (final post in posts) {
      final parent = post['parent_id'];
      final target = post['reply_to'];
      require(parent == null || roots.contains(parent));
      if (target != null) {
        require(
          parent != null &&
              target != post['id'] &&
              replyRoots[target] == parent,
        );
      }
    }
    for (final marker in withdrawn) {
      final id = marker['id'] as String;
      require(id.isNotEmpty && all.add(id));
      require(marker['author_id'] == _Board._meId);
      require(marker['parent_id'] == null || marker['parent_id'] is String);
      DateTime.parse(marker['created_at'] as String);
    }
    for (final report in reports.values.cast<Json>()) {
      require((report['reason'] as String).isNotEmpty);
      DateTime.parse(report['created_at'] as String);
    }
    for (final entry in answers.entries) {
      final a = entry.value;
      require(
        a.dayId == entry.key &&
            a.authorId == _Board._meId &&
            scenarioForAnswer(a).options.containsKey(a.optionId) &&
            a.note.runes.length <= 280,
      );
    }
    final keys = <(String, String)>{};
    for (final record in impacts) {
      require(
        ids.contains(record.senderId) &&
            keys.add((record.senderId, record.target.key)),
      );
    }
  }
}
