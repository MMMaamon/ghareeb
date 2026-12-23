part of 'demo.dart';

extension _Withdrawal on _Board {
  /// IDs are still held by reading positions, saved drafts and bookmarks.
  /// Never attach those references to a later publication.
  String _nextPostId() {
    final reserved = {for (final p in posts.followedBy(withdrawn)) p['id']};
    var index = reserved.length;
    while (reserved.contains('local-$index')) {
      index++;
    }
    return 'local-$index';
  }

  void withdraw(String id) {
    final removed = <String>{};
    posts.removeWhere((post) {
      if (post['id'] != id && post['parent_id'] != id) return false;
      removed.add(post['id'] as String);
      if (post['author_id'] == _Board._meId) {
        // Quotas must survive withdrawal. Never copy body, intent or quotes.
        withdrawn.add({
          for (final field in ['id', 'parent_id', 'author_id', 'created_at'])
            field: post[field],
        });
      }
      return true;
    });
    for (final (i, post) in posts.indexed) {
      if (removed.contains(post['reply_to'])) {
        posts[i] = withoutReplyTarget(post);
      }
    }
    impacts.removeWhere(
      (record) =>
          record.target.type != ContentType.scenario &&
          removed.contains(record.target.id),
    );
  }
}

extension _WithdrawalStorage on _DemoStorage {
  Future<void> commitWithdrawal(_Board board, Json target) async {
    final next = jsonEncode(board.toJson());
    _decode(next);
    final original = store.get(_DemoStorage.current);
    // Keep a recoverable board, but never recover a withdrawn contribution.
    // A v1 installation is otherwise preserved exactly as it was imported.
    final old = store.get(_DemoStorage.legacy);
    if (old is String) {
      _Board? legacy;
      try {
        legacy = _decode(old, v1: true);
      } on CommunityError {
        // An unreadable backup cannot be restored by this app.
      }
      if (legacy != null &&
          legacy.posts.any(
            (p) =>
                p['id'] == target['id'] &&
                p['author_id'] == target['author_id'] &&
                p['created_at'] == target['created_at'] &&
                p['body'] == target['body'],
          )) {
        legacy.withdraw(target['id'] as String);
        final data = jsonDecode(old) as Json;
        data['posts'] = legacy.posts;
        data['withdrawn'] = legacy.withdrawn;
        final updated = jsonEncode(data);
        _decode(updated, v1: true);
        await _write(_DemoStorage.legacy, updated);
      }
    }
    await _write(_DemoStorage.previous, next);
    if (store.get(_DemoStorage.current) != original) {
      throw const CommunityError('gh_busy');
    }
    await _write(_DemoStorage.current, next);
  }
}
