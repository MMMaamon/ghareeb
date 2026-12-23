part of 'world.dart';

/// An invitation refers to one public turn. It carries no message or excerpt,
/// does not add an author to the discussion, and grants no read access.
class _OpinionAudience {
  _OpinionAudience(this.world);
  final LocalWorld world;
  final views = <String, _LocalFeedView>{};
  final _channels = <String, Map<String, String>>{};

  // Both follow IDs are part of the channel. A later re-follow is a
  // different relationship, even if the two members are unchanged.
  String? channel(String from, String to) =>
      _channels.putIfAbsent(from, () => world._directChannels(from))[to];

  bool allows(String from, String to, String post) {
    final author = world.posts[post]?['author_id'];
    if (from == to ||
        world.mutedInvites67(to) ||
        author is! String ||
        author == to ||
        channel(from, to) == null) {
      return false;
    }
    for (final reader in [from, to]) {
      final view = views.putIfAbsent(
        reader,
        () => _LocalFeedView(world, reader),
      );
      if (!view._contextVisible(post, author, opinion: true)) return false;
    }
    return true;
  }

  bool current(Json row) {
    final actor = row['actor'] as String;
    final recipient = row['member'] as String;
    final target = row['post'] as String;
    final turn = world.posts[target];
    return turn != null &&
        turn['author_id'] == row['speaker'] &&
        turn['created_at'] == row['written'] &&
        channel(actor, recipient) == row['channel'] &&
        allows(actor, recipient, target);
  }
}

extension _LocalOpinions on LocalWorld {
  void _inviteOpinion(String post, String recipient, bool enabled) {
    if (viewer == recipient) throw const CommunityError('gh_invalid');
    final key = (viewer, recipient, post);
    final old = _opinionInvites[key];
    if (!enabled) {
      if (old != null) old['withdrawn'] = true;
      return;
    }
    final audience = _OpinionAudience(this);
    if (!audience.allows(viewer, recipient, post)) {
      throw const CommunityError('gh_missing');
    }

    // Retrying, including after a cancellation, cannot advance the watermark
    // or override the recipient's private choice to dismiss this invitation.
    if (old != null && audience.current(old)) {
      old['withdrawn'] = false;
      return;
    }
    final target = posts[post]!;
    _opinionInvites[key] = {
      ..._actionRecord(),
      'member': recipient,
      'post': post,
      'speaker': target['author_id'],
      'written': target['created_at'],
      'channel': audience.channel(viewer, recipient),
      'dismissed': old?['dismissed'] == true,
      'withdrawn': false,
    };
  }

  void _dismissOpinion(String id) {
    final row = _opinionInvites.values
        .where((r) => r['id'] == id && r['member'] == viewer)
        .firstOrNull;
    if (row == null ||
        row['withdrawn'] == true ||
        !_OpinionAudience(this).current(row)) {
      throw const CommunityError('gh_missing');
    }
    row['dismissed'] = true;
  }

  // A block against any person in the context must retire the link, even
  // when that person is neither the inviter nor the recipient.
  void _revokeLostOpinions() {
    if (_opinionInvites.isEmpty) return;
    final audience = _OpinionAudience(this);
    _opinionInvites.removeWhere((key, row) {
      if (!posts.containsKey(key.$3)) return true;
      if (row['withdrawn'] != true && !audience.current(row)) {
        row['withdrawn'] = true;
      }
      return false;
    });
  }

  /// Older tabs have no invitations. A damaged invitation must never
  /// invalidate the rest of a session or display as another person's alert.
  void _restoreOpinions(Object? raw) {
    if (raw is! List) return;
    final ids = <String>{};
    for (final row in raw.whereType<Json>()) {
      final created = row['created_at'],
          written = row['written'],
          channel = row['channel'];
      if (created is! String ||
          written is! String ||
          channel is! String ||
          row['dismissed'] is! bool ||
          row['withdrawn'] is! bool) {
        continue;
      }
      final timestamp = DateTime.tryParse(created);
      final origin = DateTime.tryParse(written);
      if (timestamp == null ||
          origin == null ||
          !timestamp.isAfter(origin) ||
          timestamp.millisecondsSinceEpoch > _last ||
          timestamp.toUtc().toIso8601String() != created) {
        continue;
      }
      try {
        final actor = _actionId(row['actor']),
            recipient = _actionId(row['member']);
        final id = _actionId(row['id']), post = _actionId(row['post']);
        final speaker = _actionId(row['speaker']);
        final key = (actor, recipient, post);
        if (actor == recipient ||
            speaker == recipient ||
            !members.containsKey(actor) ||
            !members.containsKey(recipient) ||
            posts[post]?['author_id'] != speaker ||
            posts[post]?['created_at'] != written ||
            _opinionInvites.containsKey(key) ||
            !ids.add(id)) {
          continue;
        }
        _opinionInvites[key] = {
          'id': id,
          'actor': actor,
          'member': recipient,
          'post': post,
          'created_at': created,
          'written': written,
          'speaker': speaker,
          'channel': channel,
          'dismissed': row['dismissed'],
          'withdrawn': row['withdrawn'],
        };
      } on CommunityError {
        continue;
      }
    }
    _revokeLostOpinions();
  }
}

extension _OpinionProjection on _LocalFeedView {
  List<Json> _visibleOpinions() {
    final list = <Json>[];
    final audience = _OpinionAudience(world);
    audience.views[me] = this;
    for (final row in world._opinionInvites.values) {
      final sent = row['actor'] == me;
      if ((!sent && (row['member'] != me || row['dismissed'] == true)) ||
          row['withdrawn'] == true ||
          !audience.current(row)) {
        continue;
      }
      final invite = <String, dynamic>{
        for (final key in ['id', 'actor', 'member', 'post', 'created_at'])
          key: row[key],
      };
      list.add(invite);
      if (!sent) {
        _notify(
          invite,
          'opinion',
          invite['actor'] as String,
          invite['post'] as String,
        );
      }
    }
    return list..sort(_LocalFeedView._newestFirst);
  }
}
