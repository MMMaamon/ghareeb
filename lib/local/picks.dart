part of 'world.dart';

const _pickLimit = 3;

String _pickNote(Object? raw, String body) {
  if (raw == null || (raw is String && raw.trim().isEmpty)) return '';
  if (raw is! String) throw const CommunityError('gh_invalid');
  final note = _postText(raw.trim());
  if (note == body || note.runes.length < 6 || note.runes.length > 180) {
    throw const CommunityError('gh_invalid');
  }
  return note;
}

extension _PickProjection on _LocalFeedView {
  /// Never project stored bodies, display identities, private reminders or
  /// reactions. Only the reference and its screened annotation can be shared.
  List<Json> _visiblePicks({String? only}) {
    final byAuthor = <String, Map<String, Json>>{};
    for (final row in world.picks) {
      final post = row['post'],
          author = row['author'],
          time = row['created_at'];
      final lens = HighlightLens.parse(row['lens']);
      if (author is! String ||
          (only != null && author != only) ||
          post is! String ||
          lens == null ||
          time is! String ||
          DateTime.tryParse(time) == null ||
          !_contextVisible(post, author)) {
        continue;
      }
      final selected = byAuthor.putIfAbsent(author, () => {});
      if (selected.length >= _pickLimit || selected.containsKey(post)) continue;
      try {
        final note = _pickNote(row['note'], _visible[post]!['body'] as String);
        selected[post] = {
          'post': post,
          'author': author,
          'lens': lens.name,
          'note': note,
          'created_at': time,
        };
      } on CommunityError {
        // A malformed local record may not bypass screening on reload.
        continue;
      }
    }
    return [for (final group in byAuthor.values) ...group.values];
  }
}

extension _LocalPicks on LocalWorld {
  void _curate(Json input) {
    if (input.containsKey('author') && input['author'] != viewer) {
      throw const CommunityError('gh_session');
    }
    final view = _LocalFeedView(this, viewer);
    bool own(Json pick) => pick['author'] == viewer;
    final mine = {
      for (final item in view._visiblePicks(only: viewer))
        item['post'] as String: item,
    };
    if (input['op'] == 'orderPicks') {
      final raw = input['posts'];
      if (raw is! List<Object?> || raw.length != mine.length) {
        throw const CommunityError('gh_invalid');
      }
      final ids = raw.map(_actionId).toList();
      if (ids.toSet().length != mine.length || !ids.every(mine.containsKey)) {
        throw const CommunityError('gh_invalid');
      }
      _replacePicks([for (final id in ids) mine[id]!]);
      return;
    }
    final post = _actionId(input['post']);
    final source = posts[post];
    if (source == null || source['author_id'] != viewer) {
      throw const CommunityError('gh_missing');
    }
    if (input['op'] == 'unpick') {
      picks.removeWhere((pick) => own(pick) && pick['post'] == post);
      return;
    }
    if (!view._contextVisible(post, viewer)) {
      throw const CommunityError('gh_missing');
    }
    final lens = HighlightLens.parse(input['lens']);
    if (lens == null) throw const CommunityError('gh_invalid');
    final note = _pickNote(input['note'], source['body'] as String);
    final current = mine[post];
    if (current == null && mine.length >= _pickLimit) {
      throw const CommunityError('gh_limit');
    }
    if (current?['lens'] == lens.name && current?['note'] == note) return;
    // Editing does not move the story ahead of another person's work.
    mine[post] = {
      'post': post,
      'author': viewer,
      'lens': lens.name,
      'note': note,
      'created_at': current?['created_at'] ?? now(),
    };
    _replacePicks(mine.values);
  }

  void _replacePicks(Iterable<Json> selected) {
    picks.removeWhere((pick) => pick['author'] == viewer);
    picks.addAll(selected);
  }
}
