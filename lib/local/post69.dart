part of 'world.dart';

/// One choice per discussion, made by the author of its opening post.
/// Neither a quote of the answer nor the answer's text is saved here.
extension LocalPost69 on LocalWorld {
  bool _validPin69(String root, Object? record, _LocalFeedView reader) {
    if (record is! Json || record['reply'] is! String) return false;
    final id = record['reply'] as String;
    final post = posts[root], reply = posts[id];
    return post != null &&
        reply != null &&
        post['parent_id'] == null &&
        reply['parent_id'] == root &&
        reply['kind'] == 'reply' &&
        reply['author_id'] != post['author_id'] &&
        record['owner'] == post['author_id'] &&
        record['speaker'] == reply['author_id'] &&
        record['written'] == reply['created_at'] &&
        reply['author_id'] is String &&
        reader._contextVisible(id, reply['author_id'] as String);
  }

  void postAction69(Json input) {
    final root = _actionId(input['root']);
    final reply = _actionId(input['reply']);
    final enabled = _actionEnabled(input);
    final author = posts[root]?['author_id'];
    if (author != viewer || !members.containsKey(viewer)) {
      throw const CommunityError('gh_forbidden');
    }
    final previous = post69[root];
    final current = previous is Json ? previous['reply'] : null;
    // A confirmation opened for an older choice cannot replace a newer one.
    if (!input.containsKey('previous') || current != input['previous']) {
      throw const CommunityError('gh_missing');
    }
    if (!enabled) {
      if (current != reply) throw const CommunityError('gh_missing');
      post69.remove(root);
      return;
    }
    guardSafety67('publish', const {});
    final pin = <String, dynamic>{
      'reply': reply,
      'speaker': posts[reply]?['author_id'],
      'written': posts[reply]?['created_at'],
      'owner': viewer,
    };
    if (!_validPin69(root, pin, _LocalFeedView(this, viewer))) {
      throw const CommunityError('gh_missing');
    }
    post69[root] = pin;
  }

  // Removing a link shared by the original participants revokes the pin.
  // Reporting or hiding it as an unrelated viewer only changes their view.
  void prunePost69() {
    if (post69.isEmpty) return;
    final views = <String, _LocalFeedView>{};
    post69.removeWhere((root, value) {
      final owner = posts[root]?['author_id'];
      if (owner is! String || !members.containsKey(owner)) return true;
      final reader = views.putIfAbsent(
        owner,
        () => _LocalFeedView(this, owner),
      );
      return !_validPin69(root, value, reader);
    });
  }

  Json postView69() {
    if (post69.isEmpty) return const {};
    final reader = _LocalFeedView(this, viewer);
    return {
      for (final row in post69.entries)
        if (_validPin69(row.key, row.value, reader))
          row.key: (row.value as Json)['reply'],
    };
  }
}
