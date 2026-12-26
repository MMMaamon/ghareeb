part of 'world.dart';

final _actionUuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
  caseSensitive: false,
);

String _actionId(Object? value) {
  if (value is! String || value.length != 36 || !_actionUuid.hasMatch(value)) {
    throw const CommunityError('gh_invalid');
  }
  return value.toLowerCase();
}

bool _actionEnabled(Json input) {
  final value = input['enabled'];
  if (value is! bool) throw const CommunityError('gh_invalid');
  return value;
}

/// Apply changes to the active local character alone. A repeated tap with
/// the same value preserves the original channel, watermark or reaction ID.
extension LocalActions on LocalWorld {
  void socialAction(Json input) {
    if (!members.containsKey(viewer) ||
        (input.containsKey('viewer') && input['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    switch (input['op']) {
      case 'ties67':
        tiesAction67(input);
      case 'safety67':
        safetyAction67(input);
        pruneTies67();
        _revokeLostOpinions();
      case 'watch71':
        watchAction71(input);
      case 'return70':
        returnAction70(input);
      case 'place69':
        placeAction69(input);
      case 'post69':
        postAction69(input);
      case 'avatar69':
        final next = input['avatar'];
        if (next is! int || next < 0 || next >= Look.count) {
          throw const CommunityError('gh_invalid');
        }
        final member = members[viewer]!;
        member['alias_avatar'] ??= member['avatar'];
        member['avatar'] = next;
      case 'daily67':
        dailyAction67(input);
      case 'pick':
      case 'unpick':
      case 'orderPicks':
        _curate(input);
      case 'inviteOpinion':
        _inviteOpinion(
          _actionId(input['post']),
          _actionId(input['member']),
          _actionEnabled(input),
        );
      case 'dismissOpinion':
        _dismissOpinion(_actionId(input['id']));
      case 'follow':
      case 'block':
        _relationship(
          _actionId(input['member']),
          _actionEnabled(input),
          block: input['op'] == 'block',
        );
        if (input['op'] == 'block' || input['enabled'] == false) {
          _revokeLostOpinions();
          pruneTies67();
        }
      case 'save':
      case 'watch':
        _markPost(
          _actionId(input['post']),
          _actionEnabled(input),
          watch: input['op'] == 'watch',
        );
      case 'later':
        _markLater(_actionId(input['post']), _actionEnabled(input));
      case 'impact':
        if (!input.containsKey('kind')) {
          throw const CommunityError('gh_invalid');
        }
        _react(_actionId(input['post']), input['kind']);
      case 'thank':
        _thank(_actionId(input['impact']), _actionEnabled(input));
      case 'report':
        _reportPost(_actionId(input['post']), input['reason']);
        _revokeLostOpinions();
      case 'seen':
        final time = now();
        final last = seen[viewer];
        if (last == null || time.compareTo(last) > 0) seen[viewer] = time;
      default:
        throw const CommunityError('gh_invalid');
    }
  }

  Json _actionRecord({String? createdAt}) => {
    'id': uuid(),
    'actor': viewer,
    'created_at': createdAt ?? now(),
  };

  void _relationship(String member, bool enabled, {required bool block}) {
    if (member == viewer) throw const CommunityError('gh_invalid');
    final rows = block ? blocks : follows;
    bool same(Json row) => row['actor'] == viewer && row['member'] == member;
    if (!enabled) {
      rows.removeWhere(same);
      return;
    }
    if (!members.containsKey(member) || (!block && blocked(viewer, member))) {
      throw const CommunityError('gh_missing');
    }
    if (!rows.any(same)) {
      rows.add({..._actionRecord(), 'member': member});
    }
    if (!block) return;
    safety67.remove('favorite93:$viewer:$member');
    safety67.remove('favorite93:$member:$viewer');
    // New mutual follows must start a new conversation after unblocking.
    bool pair(Object? a, Object? b) =>
        (a == viewer && b == member) || (a == member && b == viewer);
    follows.removeWhere((row) => pair(row['actor'], row['member']));
    watches.removeWhere(
      (row) => pair(row['actor'], posts[row['post']]?['author_id']),
    );
    later.removeWhere(
      (row) => pair(row['actor'], posts[row['post']]?['author_id']),
    );
  }

  // This private marker is independent of saves, follows and notifications.
  void _markLater(String post, bool enabled) {
    bool same(Json row) => row['actor'] == viewer && row['post'] == post;
    if (!enabled) {
      later.removeWhere(same);
      return;
    }
    final source = _postForViewer(post);
    if (!_canPlanCheckIn(source, _askedSources())) {
      throw const CommunityError('gh_missing');
    }
    if (!later.any(same)) {
      later.add({..._actionRecord(), 'post': post});
    }
  }

  void _markPost(String post, bool enabled, {required bool watch}) {
    final rows = watch ? watches : saves;
    bool same(Json row) => row['actor'] == viewer && row['post'] == post;
    if (!enabled && !watch) {
      rows.removeWhere(same);
      return;
    }
    if (!visible(viewer, post) ||
        (watch && posts[post]?['parent_id'] != null)) {
      throw const CommunityError('gh_missing');
    }
    if (!enabled) {
      rows.removeWhere(same);
      return;
    }
    if (rows.any(same)) return;
    if (watch && rows.where((row) => row['actor'] == viewer).length >= 80) {
      throw const CommunityError('gh_limit');
    }
    rows.add({..._actionRecord(), 'post': post});
  }

  void _react(String post, Object? kind) {
    bool same(Json row) => row['actor'] == viewer && row['post'] == post;
    if (kind == null) {
      impacts.removeWhere(same);
      return;
    }
    if (!ImpactKind.values.any((k) => k.name == kind)) {
      throw const CommunityError('gh_invalid');
    }
    if (!visible(viewer, post) || posts[post]?['author_id'] == viewer) {
      throw const CommunityError('gh_missing');
    }
    final previous = impacts.indexWhere(same);
    if (previous >= 0 && impacts[previous]['kind'] == kind) return;
    // Even a change back to the first kind starts a fresh private exchange.
    final row = {
      ..._actionRecord(),
      'post': post,
      'kind': kind,
      'thanked_at': null,
    };
    if (previous < 0) {
      impacts.add(row);
    } else {
      impacts[previous] = row;
    }
  }

  void _thank(String id, bool enabled) {
    final reaction = impacts.where((row) => row['id'] == id).firstOrNull;
    final post = reaction?['post'];
    final actor = reaction?['actor'];
    // A third person's thread may have become unreadable to either side.
    if (reaction == null ||
        post is! String ||
        actor is! String ||
        actor == viewer ||
        !members.containsKey(actor) ||
        posts[post]?['author_id'] != viewer ||
        !visible(viewer, post) ||
        !visible(actor, post)) {
      throw const CommunityError('gh_missing');
    }
    if (enabled) {
      reaction['thanked_at'] ??= now();
    } else {
      reaction['thanked_at'] = null;
    }
  }

  void _reportPost(String post, Object? reason) {
    if (!const {'abuse', 'privacy', 'spam'}.contains(reason)) {
      throw const CommunityError('gh_invalid');
    }
    bool own(Json row) => row['actor'] == viewer;
    bool same(Json row) => own(row) && row['post'] == post;
    if (reports.any(same)) throw const CommunityError('gh_duplicate');
    final time = now();
    final cutoff = DateTime.parse(time).subtract(const Duration(days: 1));
    final recent = reports
        .where(own)
        .where(
          (row) => DateTime.parse(row['created_at'] as String).isAfter(cutoff),
        );
    if (recent.length >= 30) throw const CommunityError('gh_limit');
    if (!visible(viewer, post) || posts[post]?['author_id'] == viewer) {
      throw const CommunityError('gh_missing');
    }
    reports.add({
      ..._actionRecord(createdAt: time),
      'post': post,
      'reason': reason,
    });
    watches.removeWhere(same);
    later.removeWhere(same);
  }
}
