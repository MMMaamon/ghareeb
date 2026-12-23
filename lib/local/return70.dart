part of 'world.dart';

/// One account of what actually happened per user-created situation. Keep it
/// with the prompt so that removing the prompt also removes its conclusion.
extension LocalReturn70 on LocalWorld {
  void returnAction70(Json data) {
    final id = _actionId(data['scenario']);
    final question = place69['prompt:$id'];
    if (question is! Json ||
        question['id'] != id ||
        question['member'] != viewer ||
        !members.containsKey(viewer)) {
      throw const CommunityError('gh_missing');
    }
    final previous = question['return70'];
    if (data.containsKey('withdraw')) {
      final target = _actionId(data['withdraw']);
      if (previous is! Json || previous['id'] != target) {
        throw const CommunityError('gh_missing');
      }
      question.remove('return70');
      return;
    }
    if (previous != null) throw const CommunityError('gh_answered');
    guardSafety67('publish');
    final visible = placeView69();
    final answers = (visible['rounds'] as Json)[id];
    if (answers is! List || answers.isEmpty) {
      throw const CommunityError('gh_missing');
    }
    final selected = data['inspiredBy'] == null
        ? null
        : _actionId(data['inspiredBy']);
    if (selected != null &&
        !answers.whereType<Json>().any((r) => r['id'] == selected)) {
      throw const CommunityError('gh_missing');
    }
    final (action, result) = placeWords69(data['action'], data['result']);
    question['return70'] = <String, dynamic>{
      'id': uuid(),
      'member': viewer,
      'scenario': id,
      'action': action,
      'result': result,
      'created_at': now(),
      if (selected != null) 'inspiredBy': selected,
    };
  }

  /// Never copy the selected speaker or their words. A participant only
  /// receives a link if they can still see the answer to the same question.
  Json placeReturns70(Json visible) {
    final rounds = visible['rounds'];
    final prompts = visible['prompts'];
    if (rounds is! Json || prompts is! List) return {};
    final result = <String, dynamic>{};
    for (final q in prompts.whereType<Json>()) {
      final id = q['id'];
      if (id is! String || rounds[id] is! List) continue;
      final answers = (rounds[id] as List).whereType<Json>();
      final owner = q['member'];
      if (owner is! String ||
          !members.containsKey(owner) ||
          blocked(viewer, owner) ||
          (owner != viewer && !answers.any((r) => r['member'] == viewer))) {
        continue;
      }
      final raw = place69['prompt:$id'];
      final saved = raw is Json ? raw['return70'] : null;
      if (saved is! Json ||
          saved['member'] != owner ||
          saved['scenario'] != id ||
          saved['created_at'] is! String ||
          DateTime.tryParse(saved['created_at'] as String) == null) {
        continue;
      }
      try {
        final (act, effect) = placeWords69(saved['action'], saved['result']);
        final link = saved['inspiredBy'];
        result[id] = <String, dynamic>{
          'id': _actionId(saved['id']),
          'member': owner,
          'scenario': id,
          'action': act,
          'result': effect,
          'created_at': saved['created_at'],
          if (link is String && answers.any((r) => r['id'] == link))
            'inspiredBy': link,
        };
      } on CommunityError {
        continue;
      }
    }
    return result;
  }
}
